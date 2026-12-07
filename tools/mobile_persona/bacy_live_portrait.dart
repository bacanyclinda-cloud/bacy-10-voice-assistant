import 'dart:async';
import 'dart:math' as math;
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
  final _repaint = ChangeNotifier();
  late final Ticker _ticker = createTicker(_tick);
  late final sdk.Session _session = context.read<sdk.Session>();
  late final sdk.Room _room = context.read<AppCtrl>().room;
  late final _memoryCallback = _openMemory;
  ui.Image? _portrait;
  sdk.RemoteAudioTrack? _requestedTrack;
  capture.AudioFrameCapture? _audio;
  StreamSubscription<sdk.AudioFrame>? _frames;
  Future<void> _audioUpdates = Future<void>.value();
  bool _picking = false, _memoryOpen = false, _speaking = false;
  bool _reduceMotion = false;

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

  Future<void> _readPortrait({bool choose = false}) async {
    if (_picking) return;
    _picking = true;
    try {
      final bytes = await _phone.invokeMethod<Uint8List>(choose ? 'faceChoose' : 'faceRead');
      if (bytes == null || bytes.isEmpty || !mounted) return;
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1080,
        allowUpscaling: false);
      final ui.FrameInfo frame;
      try {
        frame = await codec.getNextFrame();
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      final old = _portrait;
      setState(() => _portrait = frame.image);
      old?.dispose();
      if (!_ticker.isActive) _ticker.start();
      if (widget.inCall) _updateAudioTrack();
    } catch (_) {
      if (choose && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this portrait.')));
      }
    } finally {
      _picking = false;
    }
  }

  void _updateAudioTrack() {
    if (_portrait == null) return;
    final connected = _session.connectionState == sdk.ConnectionState.connected;
    final agent = connected ? _room.agentParticipant : null;
    _speaking = agent != null && _session.agent.agentState == sdk.AgentState.speaking;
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
        track: track.mediaStreamTrack, rendererId: const Uuid().v4(),
        sampleRate: 16000, channels: 1, format: sdk.AudioFormat.Int16);
      if (!started || !mounted || !identical(track, _requestedTrack)) {
        await _stopAudio();
        return;
      }
      _frames = audio.frameStream.listen((frame) {
        if (!_speaking || !identical(track, _requestedTrack) ||
            frame.channels != 1 || frame.sampleRate != 16000 ||
            frame.format != sdk.AudioFormat.Int16) return;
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

  void _tick(Duration elapsed) {
    final ready = widget.inCall &&
        _session.connectionState == sdk.ConnectionState.connected &&
        _room.agentParticipant != null;
    _performance.advance(_clock.elapsedMilliseconds,
      listening: ready && (_room.localParticipant?.isSpeaking ?? false),
      thinking: ready && _session.agent.agentState == sdk.AgentState.thinking,
      speaking: ready && _speaking,
      reduceMotion: _reduceMotion);
    _repaint.notifyListeners();
  }

  Future<bool> _openMemory() async {
    if (!mounted || _memoryOpen || ModalRoute.of(context)?.isCurrent != true) return false;
    _memoryOpen = true;
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const BacyMemoryScreen(),
    )).whenComplete(() => _memoryOpen = false));
    return true;
  }

  @override
  void dispose() {
    if (widget.inCall) {
      _room.removeListener(_updateAudioTrack);
      _session.removeListener(_updateAudioTrack);
      if (identical(bacyOpenMemoryPanel, _memoryCallback)) bacyOpenMemoryPanel = null;
    }
    _requestedTrack = null;
    unawaited(_audioUpdates.then((_) => _stopAudio()));
    _ticker.dispose();
    _portrait?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = _portrait;
    return ColoredBox(color: Colors.black, child: photo == null
      ? Center(child: TextButton.icon(
          onPressed: () => _readPortrait(choose: true),
          icon: const Icon(Icons.add_photo_alternate_outlined, color: Colors.white70),
          label: const Text('Choose portrait', style: TextStyle(color: Colors.white70)),
        ))
      : Stack(fit: StackFit.expand, children: [
          Positioned.fill(child: GestureDetector(
            onLongPress: () => _readPortrait(choose: true),
            child: Semantics(
              image: true, label: 'BACY portrait. Long press to change photo.',
              child: RepaintBoundary(child: CustomPaint(
                painter: _BacyPortraitRenderer(photo, _performance, _repaint),
              )),
            ),
          )),
          if (widget.inCall)
            Positioned(bottom: 0, right: 0, child: IconButton(
              tooltip: 'Open memory',
              onPressed: _openMemory,
              icon: const Icon(Icons.account_tree_outlined, color: Colors.white70),
            )),
        ]));
  }
}

/// A 2D image mesh with neutral landmarks for the supplied front-facing portrait.
/// The black canvas and fitted rect keep the neck and shoulders in frame.
class _BacyPortraitRenderer extends CustomPainter {
  _BacyPortraitRenderer(this.image, this.face, Listenable frames)
      : super(repaint: frames);

  final ui.Image image;
  final BacyPerformance face;
  static const _columns = 28;
  static const _rows = 36;
  static final _texture = <Offset>[
    for (var y = 0; y <= _rows; y++)
      for (var x = 0; x <= _columns; x++) Offset(x / _columns, y / _rows),
  ];
  static final _indices = Uint16List.fromList([
    for (var y = 0; y < _rows; y++)
      for (var x = 0; x < _columns; x++)
        ..._triangles(y * (_columns + 1) + x),
  ]);

  static List<int> _triangles(int i) =>
      [i, i + 1, i + _columns + 1, i + 1, i + _columns + 2, i + _columns + 1];

  static double _weight(double x, double y, double cx, double cy,
      double rx, double ry) {
    final dx = (x - cx) / rx, dy = (y - cy) / ry;
    final value = math.max(0.0, 1 - dx * dx - dy * dy);
    return value * value;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final source = Size(image.width.toDouble(), image.height.toDouble());
    final fitted = applyBoxFit(BoxFit.contain, source, size).destination;
    final rect = Alignment.center.inscribe(fitted, Offset.zero & size);

    final vertices = Float32List(_texture.length * 2);
    final uv = Float32List(_texture.length * 2);
    var index = 0;
    for (final p in _texture) {
      final x = p.dx, y = p.dy;
      var dx = 0.0, dy = 0.0;
      final mouth = _weight(x, y, .48, .515, .18, .10);
      dx += mouth * (x - .48) * (.48 * face.stretch - .37 * face.round);
      dy += mouth * math.max(y - .507, 0.0) * face.jaw * 1.55;
      for (final (eye, blink) in [(.37, face.blinkLeft), (.605, face.blinkRight)]) {
        final lid = _weight(x, y, eye, .331, .11, .048);
        dy -= (y - .331) * blink * lid * 1.35;
        dx += lid * face.gazeX * .008;
        dy -= _weight(x, y, eye, .279, .10, .049) * face.brow * .012;
        dy -= _weight(x, y, eye, .407, .12, .065) * face.cheek * .012;
      }
      final head = _weight(x, y, .49, .32, .46, .57);
      dx -= (y - .41) * face.tilt * head;
      dy += ((x - .49) * face.tilt + face.nod) * head;
      dy -= _weight(x, y, .50, .765, .56, .235) * face.breath;
      vertices[index] = rect.left + (x + dx) * rect.width;
      uv[index++] = x * source.width;
      vertices[index] = rect.top + (y + dy) * rect.height;
      uv[index++] = y * source.height;
    }

    final mesh = ui.Vertices.raw(ui.VertexMode.triangles, vertices,
      textureCoordinates: uv, indices: _indices);
    final shader = ui.ImageShader(image, TileMode.clamp, TileMode.clamp,
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
    canvas.drawVertices(mesh, BlendMode.src,
      Paint()..shader = shader..filterQuality = FilterQuality.medium);
    mesh.dispose();
    shader.dispose();
  }

  @override
  bool shouldRepaint(covariant _BacyPortraitRenderer oldDelegate) =>
      oldDelegate.image != image || oldDelegate.face != face;
}
