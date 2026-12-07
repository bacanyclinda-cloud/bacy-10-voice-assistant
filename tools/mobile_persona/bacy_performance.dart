import 'dart:math' as math;
import 'dart:typed_data';

/// Local performance controls. Face weights are 0–1, head tilt is in radians.
final class BacyPerformance {
  BacyPerformance({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final _window = Float64List(320);
  static final _windowWeights = List<double>.generate(
    320, (i) => .5 - .5 * math.cos(2 * math.pi * i / 319),
    growable: false,
  );
  static final _filters = [430, 670, 940, 1450, 2050, 2700, 3600, 4700]
      .map((hz) => 2 * math.cos(2 * math.pi * hz / 16000))
      .toList(growable: false);

  int _written = 0;
  int _readAtMs = -1000;
  double _targetJaw = 0, _targetRound = 0, _targetStretch = 0;
  double jaw = 0, round = 0, stretch = 0;
  double blinkLeft = 0, blinkRight = 0, gazeX = 0, brow = 0, cheek = 0;
  double tilt = 0, nod = 0, breath = 0;
  int _nextBlink = 2900, _blinkStart = -1000, _blinkLength = 170;
  int _lookStart = -1000, _nextLook = 0, _ackStart = -1000;
  int _accentStart = -1000;
  int _previousMs = 0;
  bool _listening = false, _thinking = false;
  double _lookDirection = 1, _tiltDirection = 1;
  double expressiveness = 1;

  /// 16 kHz mono, signed little-endian PCM from the remote audio track.
  void acceptAudio(Uint8List bytes, int nowMs) {
    if (nowMs - _readAtMs > 120) _written = 0;
    _readAtMs = nowMs;
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 1 < data.lengthInBytes; i += 2) {
      _window[_written++] = data.getInt16(i, Endian.little) / 32768;
      if (_written == _window.length) {
        _estimateMouth();
        _written = 0;
      }
    }
  }

  void _estimateMouth() {
    var sum = 0.0;
    for (final value in _window) {
      sum += value * value;
    }
    final rms = math.sqrt(sum / _window.length);
    if (rms < .008) {
      _targetJaw = _targetRound = _targetStretch = 0;
      return;
    }

    // The spectral envelope distinguishes broad articulation families.
    // These are acoustic estimates, with no transcript or forced alignment.
    final energy = _filters.map((coefficient) {
      var previous = 0.0, older = 0.0;
      for (var i = 0; i < _window.length; i++) {
        final next = _window[i] * _windowWeights[i] +
            coefficient * previous - older;
        older = previous;
        previous = next;
      }
      return math.max(0.0,
        previous * previous + older * older - coefficient * previous * older);
    }).toList(growable: false);
    final low = energy[0] + energy[1];
    final middle = energy[2] + energy[3];
    final upper = energy[4] + energy[5];
    final hiss = energy[6] + energy[7];
    final total = low + middle + upper + hiss + 1e-10;
    final open = middle / total;
    final rounded = low / total;
    final stretched = (upper + .55 * hiss) / total;
    final opening = _unit(.19 + open * .85 - hiss / total * .16);
    if (opening > .63 && _targetJaw < .35 && _readAtMs - _accentStart > 950) {
      _accentStart = _readAtMs;
    }
    _targetJaw = opening;
    _targetRound = _unit((rounded - .24) * 1.22);
    _targetStretch = _unit((stretched - .16) * 1.25);
  }

  void clearSpeech() {
    _written = 0;
    _readAtMs = -1000;
    _accentStart = -1000;
    _targetJaw = _targetRound = _targetStretch = 0;
    jaw = round = stretch = 0;
  }

  void advance(int nowMs, {required bool listening, required bool thinking,
      required bool speaking, bool reduceMotion = false}) {
    final dt = (nowMs - _previousMs).clamp(0, 80);
    _previousMs = nowMs;
    if (!speaking) {
      clearSpeech();
    } else {
      final hasFreshAudio = nowMs - _readAtMs <= 110;
      final blend = 1 - math.exp(-dt / (hasFreshAudio ? 48.0 : 27.0));
      jaw = _mix(jaw, hasFreshAudio ? _targetJaw : 0, blend);
      round = _mix(round, hasFreshAudio ? _targetRound : 0, blend);
      stretch = _mix(stretch, hasFreshAudio ? _targetStretch : 0, blend);
    }

    if (reduceMotion) {
      blinkLeft = blinkRight = gazeX = brow = cheek = tilt = nod = breath = 0;
      return;
    }

    if (listening && !_listening && nowMs - _ackStart > 2400) {
      _ackStart = nowMs + 350;
      _tiltDirection *= -1;
    }
    if (!listening && _listening && nowMs < _ackStart) _ackStart = -1000;
    if (thinking && !_thinking && nowMs >= _nextLook) {
      _lookStart = nowMs;
      _nextLook = nowMs + 2300;
      _lookDirection *= -1;
    }
    _listening = listening;
    _thinking = thinking;

    if (nowMs >= _nextBlink) {
      _blinkStart = nowMs;
      _blinkLength = thinking && _random.nextDouble() < .25
          ? 230 : 135 + _random.nextInt(50);
      _nextBlink = nowMs + 2250 + _random.nextInt(4050);
    }
    blinkLeft = _pulse((nowMs - _blinkStart) / _blinkLength);
    blinkRight = .94 * _pulse((nowMs - _blinkStart - 9) / (_blinkLength + 12));

    final energy = expressiveness.clamp(0.0, 2.0);
    final response = 1 - math.exp(-dt / 160.0);
    final acknowledge = listening && !speaking
        ? _pulse((nowMs - _ackStart) / 580) : 0.0;
    final look = !speaking && !listening
        ? _pulse((nowMs - _lookStart) / 760) : 0.0;
    final emphasis = speaking ? _pulse((nowMs - _accentStart) / 420) : 0.0;
    gazeX = _mix(gazeX, _lookDirection * look * energy, response);
    brow = _mix(brow, (acknowledge * .4 + look * .15 + emphasis * .14) * energy, response);
    cheek = _mix(cheek, acknowledge * .17 * energy, response);
    tilt = _mix(tilt, _tiltDirection * acknowledge * .022 * energy, response);
    nod = _mix(nod, (acknowledge * .009 + emphasis * .006) * energy, response);
    breath = math.sin(nowMs / 780.0 + math.sin(nowMs / 2600.0) * .4) * .002;
  }

  static double _unit(double x) => x.clamp(0.0, 1.0);
  static double _mix(double from, double to, double blend) =>
      from + (to - from) * blend;
  static double _pulse(double phase) =>
      phase <= 0 || phase >= 1 ? 0 : math.pow(math.sin(math.pi * phase), 2).toDouble();
}
