import 'dart:math' as math;
import 'dart:typed_data';

import 'bacy_face_surface.dart';

/// Local performance controls. Face weights are 0–1, head tilt is in radians.
final class BacyPerformance {
  BacyPerformance({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final _window = Float64List(320);
  static final _windowWeights = List<double>.generate(
    320,
    (i) => .5 - .5 * math.cos(2 * math.pi * i / 319),
    growable: false,
  );
  static final _filters = [
    430,
    670,
    940,
    1450,
    2050,
    2700,
    3600,
    4700,
  ].map((hz) => 2 * math.cos(2 * math.pi * hz / 16000)).toList(growable: false);

  int _written = 0;
  int _readAtMs = -1000, _chunkAtMs = -1000;
  double? _pitchBaselineHz;
  double _pitchLift = 0;
  int _pitchAtMs = -1000;

  /// Detected fundamental frequency of recent voiced PCM, not a voice setting.
  double? speechPitchHz;
  double _targetJaw = 0, _targetRound = 0, _targetStretch = 0;
  double jaw = 0, round = 0, stretch = 0;
  double blinkLeft = 0, blinkRight = 0, gazeX = 0, brow = 0, cheek = 0;
  double tilt = 0, nod = 0, breath = 0;
  double yaw = 0, pitch = 0, neck = 0, sway = 0, gazeY = 0;
  double lean = 0, shoulderTurn = 0;
  int _phraseStart = -5000;
  int _lastVoicedFrame = -5000;
  double _phraseDirection = 1;
  double smile = 0, squint = 0, anger = 0;
  int _requestedUntil = 0;
  BacyDelivery _requested = BacyDelivery.neutral;
  int _expressionUntil = 0;
  BacyDelivery _delivery = BacyDelivery.neutral;

  FacePose get pose => (
    yaw: yaw,
    pitch: pitch,
    roll: tilt,
    neck: neck,
    sway: sway,
    breath: breath,
    lean: lean,
    shoulderTurn: shoulderTurn,
    jaw: jaw,
    round: round,
    stretch: stretch,
    smile: smile,
    anger: anger,
    squint: squint,
    cheek: cheek,
    brow: brow,
    blinkLeft: blinkLeft,
    blinkRight: blinkRight,
    gazeX: gazeX,
    gazeY: gazeY,
  );

  void setDelivery(String transcript, int nowMs) {
    _delivery = BacyDelivery.fromTranscript(transcript);
    _expressionUntil = nowMs + 2100;
  }

  static final _request = RegExp(
    r"^(?:bacy\s+)?(?:(?:can|could|would) you )?(?:please )?"
    r"(?:show(?: me)? (?:an? |your )?|make (?:an? |your )?|give me (?:an? )?)"
    r"(angry|happy|serious) face(?: please)?$",
  );

  bool requestExpression(String transcript, int nowMs) {
    final line = transcript
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final request = _request.firstMatch(line);
    if (request == null) return false;
    _requested = switch (request.group(1)) {
      'angry' => BacyDelivery.angry,
      'happy' => BacyDelivery.amused,
      _ => BacyDelivery.serious,
    };
    _requestedUntil = nowMs + 1850;
    return true;
  }

  void clearDelivery() {
    _delivery = BacyDelivery.neutral;
    _expressionUntil = 0;
  }

  int _nextBlink = 2900, _blinkStart = -1000, _blinkLength = 170;
  int _lookStart = -1000, _nextLook = 0, _ackStart = -3000;
  int _accentStart = -1000;
  int _nextListeningAck = 0;
  int _previousMs = 0;
  bool _listening = false, _thinking = false;
  double _lookDirection = 1, _tiltDirection = 1;
  double expressiveness = 1;

  /// 16 kHz mono, signed little-endian PCM from the remote audio track.
  void acceptAudio(Uint8List bytes, int nowMs) {
    if (bytes.length < 2) return;
    if (nowMs - _chunkAtMs > 120) _written = 0;
    _chunkAtMs = nowMs;
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 1 < data.lengthInBytes; i += 2) {
      _window[_written++] = data.getInt16(i, Endian.little) / 32768;
      if (_written == _window.length) {
        _readAtMs = nowMs;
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
      speechPitchHz = null;
      _pitchLift = 0;
      if (_readAtMs - _pitchAtMs > 320) _pitchBaselineHz = null;
      return;
    }

    if (_readAtMs - _lastVoicedFrame >= 230) {
      _phraseStart = _readAtMs;
      _phraseDirection *= -1;
    }
    _lastVoicedFrame = _readAtMs;
    _measurePitch();

    // The spectral envelope distinguishes broad articulation families.
    // These are acoustic estimates, with no transcript or forced alignment.
    final energy = _filters
        .map((coefficient) {
          var previous = 0.0, older = 0.0;
          for (var i = 0; i < _window.length; i++) {
            final next =
                _window[i] * _windowWeights[i] + coefficient * previous - older;
            older = previous;
            previous = next;
          }
          return math.max(
            0.0,
            previous * previous +
                older * older -
                coefficient * previous * older,
          );
        })
        .toList(growable: false);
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

  // Estimate voiced pitch from normalized autocorrelation at 8 kHz.
  // This separate cue never changes lip shapes or the audio itself.
  void _measurePitch() {
    var mean = 0.0;
    for (var i = 0; i < _window.length; i++) {
      mean += _window[i];
    }
    mean /= _window.length;
    const minLag = 25, maxLag = 114; // ~70–320 Hz
    var older = -1.0, previous = -1.0;
    var lag = 0;
    for (var d = minLag - 1; d <= maxLag + 1; d++) {
      var xy = 0.0, xx = 0.0, yy = 0.0;
      for (var i = 0; i + 2 * d + 1 < _window.length; i += 2) {
        final x = (_window[i] + _window[i + 1]) * .5 - mean;
        final y = (_window[i + 2 * d] + _window[i + 2 * d + 1]) * .5 - mean;
        xy += x * y;
        xx += x * x;
        yy += y * y;
      }
      final score = xy / math.sqrt(xx * yy + 1e-12);
      if (d >= minLag + 1 &&
          previous >= .82 &&
          previous > older &&
          previous >= score) {
        lag = d - 1;
        break;
      }
      older = previous;
      previous = score;
    }
    if (lag == 0) {
      speechPitchHz = null;
      _pitchLift = 0;
      if (_readAtMs - _pitchAtMs > 320) _pitchBaselineHz = null;
      return;
    }
    final hz = 8000 / lag;
    speechPitchHz = hz;
    final baseline = _pitchBaselineHz;
    _pitchAtMs = _readAtMs;
    if (baseline == null || hz / baseline > 1.8 || hz / baseline < .56) {
      _pitchBaselineHz = hz;
      _pitchLift = 0;
      return;
    }
    _pitchLift = (math.log(hz / baseline) * 2.8).clamp(-.65, 1.0);
    _pitchBaselineHz = _mix(baseline, hz, .045);
  }

  void clearSpeech() {
    _written = 0;
    _readAtMs = _chunkAtMs = _pitchAtMs = -1000;
    speechPitchHz = _pitchBaselineHz = null;
    _pitchLift = 0;
    _accentStart = -1000;
    _phraseStart = _lastVoicedFrame = -5000;
    _targetJaw = _targetRound = _targetStretch = 0;
    jaw = round = stretch = 0;
  }

  void advance(
    int nowMs, {
    required bool listening,
    required bool thinking,
    required bool speaking,
    bool reduceMotion = false,
  }) {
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

    final voicedLift = speaking && nowMs - _pitchAtMs <= 85 ? _pitchLift : 0.0;
    if (nowMs - _pitchAtMs > 85) speechPitchHz = null;

    if (reduceMotion) {
      blinkLeft = blinkRight = gazeX = gazeY = brow = cheek = tilt = nod =
          breath = 0;
      yaw = pitch = neck = sway = smile = squint = anger = lean = shoulderTurn =
          0;
      return;
    }

    // A long listening turn gets occasional, irregular acknowledgements.
    // Never schedule a listening gesture while the agent is speaking/thinking.
    final attentive = listening && !speaking && !thinking;
    if (attentive && !_listening) {
      if (nowMs - _ackStart > 2400) {
        _ackStart = nowMs + 350;
        _tiltDirection *= -1;
      }
      _nextListeningAck = nowMs + 5200 + _random.nextInt(4200);
    } else if (attentive && nowMs >= _nextListeningAck) {
      _ackStart = nowMs + 120 + _random.nextInt(220);
      _tiltDirection *= -1;
      _nextListeningAck = nowMs + 5200 + _random.nextInt(4200);
    }
    if (!attentive && _listening) _ackStart = -3000;
    if (thinking && !_thinking && nowMs >= _nextLook) {
      _lookStart = nowMs;
      _nextLook = nowMs + 2300;
      _lookDirection *= -1;
    }
    _listening = attentive;
    _thinking = thinking;

    if (nowMs >= _nextBlink) {
      _blinkStart = nowMs;
      _blinkLength = thinking && _random.nextDouble() < .25
          ? 230
          : 135 + _random.nextInt(50);
      _nextBlink = nowMs + 2250 + _random.nextInt(4050);
    }
    blinkLeft = _pulse((nowMs - _blinkStart) / _blinkLength);
    blinkRight = .94 * _pulse((nowMs - _blinkStart - 9) / (_blinkLength + 12));

    final energy = expressiveness.clamp(0.0, 2.0);
    final response = 1 - math.exp(-dt / 160.0);
    final acknowledge = attentive
        ? _pulse((nowMs - _ackStart) / 580)
        : 0.0;
    final look = !speaking && !listening
        ? _pulse((nowMs - _lookStart) / 760)
        : 0.0;
    final emphasis = speaking ? _pulse((nowMs - _accentStart) / 520) : 0.0;
    final phrase = speaking ? _pulse((nowMs - _phraseStart + 95) / 1050) : 0.0;
    final weightShift = 1 - math.exp(-dt / 240.0);
    lean = _mix(
      lean,
      (acknowledge * .042 + phrase * .033 + look * .016) * energy,
      weightShift,
    );
    shoulderTurn = _mix(
      shoulderTurn,
      (_tiltDirection * acknowledge * .095 +
              _phraseDirection * phrase * .115 -
              _lookDirection * look * .040) *
          energy,
      weightShift,
    );
    final delivery = nowMs < _requestedUntil
        ? _requested
        : speaking && nowMs < _expressionUntil
        ? _delivery
        : BacyDelivery.neutral;
    final angerTarget = delivery == BacyDelivery.angry ? .9 : 0.0;
    anger = _mix(anger, angerTarget * energy, response);
    final amused = delivery == BacyDelivery.amused ? .63 : 0.0;
    final serious = delivery == BacyDelivery.serious;
    final concern = delivery == BacyDelivery.concerned ? .37 : 0.0;
    final question = delivery == BacyDelivery.question ? .38 : 0.0;
    smile = _mix(smile, (amused + acknowledge * .12) * energy, response);
    squint = _mix(
      squint,
      (amused * .42 + (serious ? .26 : 0) + angerTarget * .6) * energy,
      response,
    );
    gazeY = _mix(gazeY, -look * .46 * energy, response);
    yaw = _mix(
      yaw,
      (_tiltDirection * acknowledge * .082 +
              _lookDirection * look * .15 -
              _tiltDirection * emphasis * .055 +
              _phraseDirection * phrase * .079) *
          energy,
      response,
    );
    pitch = _mix(
      pitch,
      (acknowledge * .092 -
              look * .052 +
              emphasis * .079 +
              phrase * .037 -
              voicedLift * .047 +
              angerTarget * .041) *
          energy,
      response,
    );
    neck = _mix(
      neck,
      (acknowledge * .52 + emphasis * .29 + jaw * .11 + angerTarget * .26) *
          energy,
      response,
    );
    sway = _mix(
      sway,
      (_tiltDirection * acknowledge * .032 +
              _lookDirection * look * .021 +
              _phraseDirection * phrase * .026) *
          energy,
      response,
    );
    gazeX = _mix(gazeX, _lookDirection * look * energy, response);
    brow = _mix(
      brow,
      (acknowledge * .4 +
              look * .15 +
              emphasis * .14 +
              math.max(0.0, voicedLift) * .23 +
              concern +
              question) *
          energy,
      response,
    );
    cheek = _mix(
      cheek,
      (acknowledge * .17 + amused * .41 + stretch * .12 + phrase * .10) *
          energy,
      response,
    );
    tilt = _mix(
      tilt,
      (_tiltDirection * acknowledge * .045 - _phraseDirection * phrase * .033) *
          energy,
      response,
    );
    nod = _mix(nod, (acknowledge * .009 + emphasis * .006) * energy, response);
    final breathing = math.sin(nowMs / 780.0 + math.sin(nowMs / 2600.0) * .4);
    // Let the collar/shoulders settle into a voiced phrase, without bouncing.
    final collarLift =
        (breathing * .0024 +
            math.max(0.0, voicedLift) * .0025 +
            emphasis * .0015) *
        energy.clamp(0.0, 1.3);
    breath = _mix(breath, collarLift, response);
  }

  static double _unit(double x) => x.clamp(0.0, 1.0);
  static double _mix(double from, double to, double blend) =>
      from + (to - from) * blend;
  static double _pulse(double phase) => phase <= 0 || phase >= 1
      ? 0
      : math.pow(math.sin(math.pi * phase), 2).toDouble();
}

/// Visual delivery hints extracted locally from the assistant's own words.
/// These cues neither label the user nor change turn-taking or tool access.
enum BacyDelivery {
  neutral,
  amused,
  serious,
  concerned,
  angry,
  question;

  static final _laugh = RegExp(
    r'(^|[^a-z])(ha ha|haha|heh|that got me|that was funny|good one)([^a-z]|$)',
  );
  static final _serious = RegExp(
    r'^(seriously|jokes aside|on a serious note|look,|again\?)',
  );
  static final _concern = RegExp(
    r"^(that sounds (rough|hard|frustrating)|i (hear|understand) you|yeah,? i understand)",
  );

  static BacyDelivery fromTranscript(String text) {
    final line = text.trim().toLowerCase();
    if (_serious.hasMatch(line)) return serious;
    if (_concern.hasMatch(line)) return concerned;
    if (_laugh.hasMatch(line)) return amused;
    return line.endsWith('?') ? question : neutral;
  }
}
