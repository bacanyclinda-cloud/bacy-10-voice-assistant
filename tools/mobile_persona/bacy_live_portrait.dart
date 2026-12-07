import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:livekit_client/livekit_client.dart' as sdk;
// LiveKit exposes audio frame types publicly, but only exports the capture
// factory internally. The Android implementation accepts remote tracks.
// ignore: implementation_imports
import 'package:livekit_client/src/audio/audio_frame_capture.dart' as capture;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../controllers/app_ctrl.dart';
import '../screens/bacy10_memory_screen.dart';
import '../support/bacy_performance.dart';
import '../support/bacy_performance_atlas.dart';
import '../support/bacy_agent_video.dart';
import '../support/bacy_face_surface.dart';

class BacyLivePortrait extends StatefulWidget {
  const BacyLivePortrait({super.key, this.inCall = false});

  final bool inCall;

  @override
  State<BacyLivePortrait> createState() => _BacyLivePortraitState();
}

class _BacyLivePortraitState extends State<BacyLivePortrait>
    with SingleTickerProviderStateMixin {
  static const _phone = MethodChannel('bacy10/phone');
  final _performance = BacyPerformance();
  final _clock = Stopwatch()..start();
  final _repaint = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);
  late final sdk.Session _session = context.read<sdk.Session>();
  late final sdk.Room _room = context.read<AppCtrl>().room;
  late final _memoryCallback = _openMemory;
  ui.Image? _portrait, _mouth;
  BacyPerformanceAtlas? _atlas;
  BacyFaceRig _rig = BacyFaceRig.generic;
  String? _lastDelivery, _lastExpressionMessage;
  sdk.ReceivedMessage? _checkedUserMessage;
  DateTime? _speakingSince;
  sdk.RemoteAudioTrack? _requestedTrack;
  capture.AudioFrameCapture? _audio;
  StreamSubscription<sdk.AudioFrame>? _frames;
  Future<void> _audioUpdates = Future<void>.value();
  bool _memoryOpen = false, _speaking = false;
  bool _reduceMotion = false;
  bool _initialPortraitRead = false;

  @override
  void initState() {
    super.initState();
    if (widget.inCall) {
      _room.addListener(_updateAudioTrack);
      _session.addListener(_updateAudioTrack);
      bacyOpenMemoryPanel = _memoryCallback;
    }
    unawaited(_readPortrait());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  Future<void> _readPortrait() async {
    try {
      try {
        final data = await rootBundle.load('assets/bacy_performance.atlas');
        final atlas = await BacyPerformanceAtlas.decode(data);
        if (!mounted) {
          atlas.dispose();
          return;
        }
        setState(() => _atlas = atlas);
        if (!_ticker.isActive) _ticker.start();
        if (widget.inCall) _updateAudioTrack();
        return;
      } catch (_) {
        // Older private installations still have a single fitted portrait.
      }
      final bytes = await _phone.invokeMethod<Uint8List>('faceRead');
      if (bytes == null || bytes.isEmpty || !mounted) return;
      final rig = BacyFaceRig.fromPng(bytes) ?? BacyFaceRig.generic;
      final image = await _decode(bytes, 1080);
      final mouthBytes = rig.mouth;
      ui.Image? mouth;
      if (mouthBytes != null) {
        try {
          mouth = await _decode(mouthBytes, 112);
        } on Exception {
          // A damaged optional oral texture must leave the head usable.
        }
      }
      if (!mounted) {
        image.dispose();
        mouth?.dispose();
        return;
      }
      final old = _portrait;
      final oldMouth = _mouth;
      setState(() {
        _portrait = image;
        _mouth = mouth;
        _rig = rig;
      });
      old?.dispose();
      oldMouth?.dispose();
      if (!_ticker.isActive) _ticker.start();
      if (widget.inCall) _updateAudioTrack();
    } catch (_) {
      // A missing or unreadable local asset leaves the call available.
    } finally {
      if (mounted && !_initialPortraitRead) {
        setState(() => _initialPortraitRead = true);
      }
    }
  }

  Future<ui.Image> _decode(Uint8List bytes, int width) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: width,
      allowUpscaling: false,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  void _updateDelivery(bool speaking) {
    if (!speaking) {
      _speakingSince = null;
      _lastDelivery = null;
      _performance.clearDelivery();
      return;
    }
    final started = _speakingSince ??= DateTime.now();
    for (final message in _session.messages.reversed) {
      final content = message.content;
      if (content is! sdk.AgentTranscript) continue;
      if (message.timestamp.isBefore(
        started.subtract(const Duration(milliseconds: 700)),
      ))
        return;
      if (_lastDelivery != content.text) {
        _lastDelivery = content.text;
        _performance.setDelivery(content.text, _clock.elapsedMilliseconds);
      }
      return;
    }
  }

  void _updateAudioTrack() {
    if (_atlas == null && _portrait == null) return;
    final connected = _session.connectionState == sdk.ConnectionState.connected;
    final agent = connected ? _room.agentParticipant : null;
    _speaking =
        agent != null && _session.agent.agentState == sdk.AgentState.speaking;
    _updateDelivery(_speaking);
    if (!_speaking) _performance.clearSpeech();
    sdk.RemoteAudioTrack? next;
    for (final publication in agent?.audioTrackPublications ?? []) {
      final track = publication.track;
      if (!publication.muted && track is sdk.RemoteAudioTrack) {
        next = track;
        break;
      }
    }
    if (identical(next, _requestedTrack)) return;
    _requestedTrack = next;
    _performance.clearSpeech();
    _audioUpdates = _audioUpdates.then((_) => _switchAudio(next));
  }

  Future<void> _switchAudio(sdk.RemoteAudioTrack? track) async {
    await _stopAudio();
    if (!mounted || track == null || !identical(track, _requestedTrack)) return;
    final audio = capture.createAudioFrameCapture();
    _audio = audio;
    try {
      final started = await audio.start(
        track: track.mediaStreamTrack,
        rendererId: const Uuid().v4(),
        sampleRate: 16000,
        channels: 1,
        format: sdk.AudioFormat.Int16,
      );
      if (!started || !mounted || !identical(track, _requestedTrack)) {
        await _stopAudio();
        return;
      }
      _frames = audio.frameStream.listen((frame) {
        if (!_speaking ||
            !identical(track, _requestedTrack) ||
            frame.channels != 1 ||
            frame.sampleRate != 16000 ||
            frame.format != sdk.AudioFormat.Int16)
          return;
        _performance.acceptAudio(frame.data, _clock.elapsedMilliseconds);
      }, onError: (Object _) => _performance.clearSpeech());
    } catch (_) {
      // The portrait still renders and LiveKit still owns audio playback.
      await _stopAudio();
    }
  }

  Future<void> _stopAudio() async {
    final frames = _frames;
    final audio = _audio;
    _frames = null;
    _audio = null;
    try {
      await frames?.cancel();
    } catch (_) {}
    try {
      await audio?.stop();
    } catch (_) {}
  }

  void _checkRequestedExpression(int nowMs) {
    for (final message in _session.messages.reversed) {
      final content = message.content;
      if (content is! sdk.UserTranscript) continue;
      if (_lastExpressionMessage == message.id ||
          identical(_checkedUserMessage, message))
        return;
      _checkedUserMessage = message;
      if (DateTime.now().difference(message.timestamp).inSeconds < 5 &&
          _performance.requestExpression(content.text, nowMs)) {
        _lastExpressionMessage = message.id;
      }
      return;
    }
  }

  void _tick(Duration elapsed) {
    final ready =
        widget.inCall &&
        _session.connectionState == sdk.ConnectionState.connected &&
        _room.agentParticipant != null;
    final nowMs = _clock.elapsedMilliseconds;
    final listening = ready && (_room.localParticipant?.isSpeaking ?? false);
    if (ready && !listening) _checkRequestedExpression(nowMs);
    _performance.advance(
      nowMs,
      listening: listening,
      thinking: ready && _session.agent.agentState == sdk.AgentState.thinking,
      speaking: ready && _speaking,
      reduceMotion: _reduceMotion,
    );
    _repaint.value++;
  }

  Future<bool> _openMemory() async {
    if (!mounted || _memoryOpen || ModalRoute.of(context)?.isCurrent != true)
      return false;
    _memoryOpen = true;
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(builder: (_) => const BacyMemoryScreen()),
          )
          .whenComplete(() => _memoryOpen = false),
    );
    return true;
  }

  @override
  void dispose() {
    if (widget.inCall) {
      _room.removeListener(_updateAudioTrack);
      _session.removeListener(_updateAudioTrack);
      if (identical(bacyOpenMemoryPanel, _memoryCallback))
        bacyOpenMemoryPanel = null;
    }
    _requestedTrack = null;
    unawaited(_audioUpdates.then((_) => _stopAudio()));
    _ticker.dispose();
    _atlas?.dispose();
    _portrait?.dispose();
    _mouth?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = _portrait;
    final atlas = _atlas;
    final localFace = atlas != null
        ? Semantics(
            image: true,
            label: 'BACY performance avatar',
            child: RepaintBoundary(
              child: CustomPaint(
                painter: BacyAtlasPainter(atlas, _performance, _repaint),
              ),
            ),
          )
        : photo != null
        ? Semantics(
            image: true,
            label: 'BACY avatar',
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BacyPortraitRenderer(
                  photo,
                  _mouth,
                  _rig,
                  _performance,
                  _repaint,
                ),
              ),
            ),
          )
        : Center(
            child: _initialPortraitRead
                ? const Text(
                    'Avatar unavailable',
                    style: TextStyle(color: Colors.white70),
                  )
                : const CircularProgressIndicator(
                    color: Colors.white60,
                    strokeWidth: 1.6,
                  ),
          );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.35, -.42),
          radius: 1.12,
          colors: [Color(0xff61483b), Color(0xff49332a), Color(0xff2b1b15)],
          stops: [0, .54, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.inCall)
            ListenableBuilder(
              listenable: _room,
              child: localFace,
              builder: (_, local) {
                final video = bacyAvatarVideo(_room);
                if (video == null) return local!;
                return sdk.VideoTrackRenderer(
                  video,
                  key: ObjectKey(video),
                  mirrorMode: sdk.VideoViewMirrorMode.off,
                  fit: sdk.VideoViewFit.contain,
                  placeholderBuilder: (_) => local!,
                );
              },
            )
          else
            localFace,
          Positioned(
            bottom: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Open memory',
              onPressed: _openMemory,
              icon: const Icon(
                Icons.account_tree_outlined,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders a textured frontal surface and the oral detail on the same pose.
class _BacyPortraitRenderer extends CustomPainter {
  _BacyPortraitRenderer(
    this.image,
    this.mouth,
    this.rig,
    this.face,
    Listenable frames,
  ) : surface = BacyFaceSurface(rig, image.width / image.height),
      texture = Float32List.fromList([
        for (var i = 0; i < BacyFaceSurface.uv.length; i++)
          BacyFaceSurface.uv[i] * (i.isEven ? image.width : image.height),
      ]),
      super(repaint: frames);

  final ui.Image image;
  final ui.Image? mouth;
  final BacyFaceRig rig;
  final BacyPerformance face;
  final BacyFaceSurface surface;
  final Float32List texture;
  static final _identity = Float64List.fromList([
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final source = Size(image.width.toDouble(), image.height.toDouble());
    final fitted = applyBoxFit(BoxFit.contain, source, size).destination;
    final rect = Alignment.center.inscribe(fitted, Offset.zero & size);
    final pose = face.pose;
    surface.project(pose);

    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rect.left, rect.top);
    canvas.scale(rect.width, rect.height);
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      surface.vertices,
      textureCoordinates: texture,
      indices: BacyFaceSurface.triangles,
      colors: surface.colors,
    );
    final shader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      _identity,
    );
    canvas.drawVertices(mesh, BlendMode.modulate, Paint()..shader = shader);
    mesh.dispose();
    shader.dispose();

    final oralTexture = mouth;
    if (oralTexture != null && (pose.jaw > .11 || pose.smile > .35)) {
      final points = surface.aperture(pose);
      final shape = Path()
        ..moveTo(points[0].x, points[0].y)
        ..quadraticBezierTo(
          points[1].x,
          points[1].y * 2 - points[0].y,
          points[2].x,
          points[2].y,
        )
        ..quadraticBezierTo(
          points[3].x,
          points[3].y * 2 - points[2].y,
          points[0].x,
          points[0].y,
        )
        ..close();
      canvas.save();
      canvas.clipPath(shape);
      canvas.drawImageRect(
        oralTexture,
        Rect.fromLTWH(
          0,
          0,
          oralTexture.width.toDouble(),
          oralTexture.height.toDouble(),
        ),
        shape.getBounds(),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Colors.white.withValues(
            alpha: ((pose.jaw + pose.smile * .4 - .09) * 4.5).clamp(0.0, 1.0),
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BacyPortraitRenderer oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.mouth != mouth ||
      oldDelegate.rig != rig ||
      oldDelegate.face != face;
}
