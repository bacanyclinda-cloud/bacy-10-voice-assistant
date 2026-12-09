// On-device neural synthesis. No OpenAI speech endpoint, Android TTS or LiveKit.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:audioplayers/audioplayers.dart';

String _synthesize(String root, String filename, String text) {
  sherpa.initBindings();
  final engine = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
    model: sherpa.OfflineTtsModelConfig(
      kokoro: sherpa.OfflineTtsKokoroModelConfig(
        model: '$root/model.int8.onnx',
        voices: '$root/voices.bin',
        tokens: '$root/tokens.txt',
        dataDir: '$root/espeak-ng-data',
      ),
      numThreads: 2, debug: false, provider: 'cpu',
    ),
  ));
  try {
    final audio = engine.generate(text: text, sid: 9, speed: 1.0);
    if (audio.samples.isEmpty || !sherpa.writeWave(
        filename: filename, samples: audio.samples, sampleRate: audio.sampleRate)) {
      throw StateError('Neural speech generation failed.');
    }
    return filename;
  } finally { engine.free(); }
}

Future<String> _synthesizeOffThread((String, String, String) request) =>
    Isolate.run(() => _synthesize(request.$1, request.$2, request.$3));

class OfflineSystemVoiceUnavailable implements Exception {
  const OfflineSystemVoiceUnavailable();
}

class ChatGptPlanVoice {
  ChatGptPlanVoice({this.useInstalledAndroidVoice = false});
  final bool useInstalledAndroidVoice;
  static const _installed = MethodChannel('bacy10/installed-voice');
  bool get _usingInstalled => useInstalledAndroidVoice && Platform.isAndroid;
  static const _prefix = 'assets/chatgpt_kokoro/';
  final _player = AudioPlayer();
  static Future<String>? _assets;
  bool _closed = false;
  int _speechEpoch = 0;
  bool _speaking = false;
  Completer<void>? _playbackDone;

  Future<String> _prepare() async {
    final support = await getApplicationSupportDirectory();
    final root = Directory('${support.path}/bacy-kokoro-v019-int8');
    final ready = File('${root.path}/ready-v1');
    if (await ready.exists() &&
        await File('${root.path}/model.int8.onnx').exists() &&
        await File('${root.path}/voices.bin').exists() &&
        await File('${root.path}/tokens.txt').exists() &&
        await Directory('${root.path}/espeak-ng-data').exists()) {
      return root.path;
    }
    if (await root.exists()) await root.delete(recursive: true);
    await root.create(recursive: true);
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final files = manifest.listAssets().where((key) => key.startsWith(_prefix)).toList();
    if (!files.contains('${_prefix}model.int8.onnx') ||
        !files.contains('${_prefix}voices.bin') ||
        !files.contains('${_prefix}tokens.txt') ||
        !files.any((key) => key.startsWith('${_prefix}espeak-ng-data/'))) {
      throw StateError('Kokoro assets missing from this build.');
    }
    for (final key in files) {
      final relative = key.substring(_prefix.length);
      if (relative.split('/').any((part) => part.isEmpty || part == '..' || part == '.')) {
        throw StateError('Invalid bundled model asset.');
      }
      final target = File('${root.path}/$relative');
      await target.parent.create(recursive: true);
      final data = await rootBundle.load(key);
      await target.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    }
    await ready.writeAsString('ready', flush: true);
    return root.path;
  }

  Future<String> _sharedAssets() async {
    final pending = _assets ??= _prepare();
    try {
      return await pending;
    } catch (_) {
      if (identical(_assets, pending)) _assets = null;
      rethrow;
    }
  }

  // Speak a bounded paragraph in sentence chunks; run ONNX off the UI isolate.
  // This is intentionally not the OpenAI voice.
  Future<void> speak(String text) async {
    if (_closed || _speaking || text.trim().isEmpty) return;
    _speaking = true;
    final epoch = ++_speechEpoch;
    Directory? temp;
    try {
      if (_usingInstalled) {
        final clipped=String.fromCharCodes(text.runes.take(800));
        try {
          final ok=await _installed.invokeMethod<bool>('speak', {'text':clipped})
              .timeout(const Duration(seconds:55));
          if(ok!=true&&epoch==_speechEpoch&&!_closed)throw const OfflineSystemVoiceUnavailable();
        } on TimeoutException {
          await _installed.invokeMethod<void>('stop');
          throw const OfflineSystemVoiceUnavailable();
        } on PlatformException {
          throw const OfflineSystemVoiceUnavailable();
        }
        return;
      }
      final root = await _sharedAssets();
      if (_closed || epoch != _speechEpoch) return;
      final cache = await getTemporaryDirectory();
      temp = await cache.createTemp('bacy-voice-');
      final spoken = String.fromCharCodes(text.runes.take(4000));
      final parts = RegExp(r'.{1,500}(?:[.!?]\s+|\s+|$)|.{1,500}', dotAll: true)
          .allMatches(spoken).map((m) => m.group(0)!.trim()).where((s) => s.isNotEmpty);
      for (final part in parts) {
        if (_closed || epoch != _speechEpoch) break;
        final file = '${temp.path}/speech.wav';
        await _synthesizeOffThread((root, file, part));
        if (_closed || epoch != _speechEpoch) break;
        final done = Completer<void>();
        _playbackDone = done;
        final listener = _player.onPlayerComplete.listen((_) {
          if (!done.isCompleted) done.complete();
        });
        try {
          await _player.play(DeviceFileSource(file));
          await done.future.timeout(const Duration(minutes: 5));
        } finally {
          _playbackDone = null;
          await listener.cancel();
          if (!_closed) await _player.stop();
          if (await File(file).exists()) await File(file).delete();
        }
      }
    } finally {
      if (temp != null && await temp.exists()) await temp.delete(recursive: true);
      _speaking = false;
    }
  }

  Future<void> interrupt() async {
    _speechEpoch++;
    final done = _playbackDone;
    if (done != null && !done.isCompleted) done.complete();
    if (_usingInstalled) { await _installed.invokeMethod<void>('stop'); }
    if (!_closed) await _player.stop();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final done = _playbackDone;
    if (done != null && !done.isCompleted) done.complete();
    try{if(_usingInstalled)await _installed.invokeMethod<void>('stop');}finally{await _player.dispose();}
  }
}
