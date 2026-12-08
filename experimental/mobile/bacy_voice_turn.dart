import 'dart:math' as math;
import 'dart:typed_data';

enum BacyVoiceEdge { continueListening, endSpeech, noSpeech }

/// 20 ms PCM16 / 16 kHz frames. Counts audio samples, not timer ticks.
class BacyVoiceTurn {
  int _frames = 0;
  int _loud = 0;
  int _quiet = 0;
  int _samples = 0;
  int _energy = 0;
  int? _low;
  double _noise = .003;
  bool _spoken = false;

  BacyVoiceEdge add(Uint8List chunk) {
    for (final byte in chunk) {
      final low = _low;
      if (low == null) {
        _low = byte;
        continue;
      }
      _low = null;
      final word = low | (byte << 8);
      final sample = word >= 32768 ? word-65536 : word;
      _energy += sample * sample;
      if (++_samples != 320) continue;
      _frames++;
      final average = _energy / 320 / (32768 * 32768);
      _samples = _energy = 0;
      final gate = (_noise * 3).clamp(.009, .035).toDouble();
      if (average >= gate * gate) {
        _quiet = 0;
        if (++_loud >= 8) _spoken = true;
      } else {
        _loud = 0;
        if (!_spoken) {
          _noise = _noise * .98 + math.sqrt(average) * .02;
        } else if (++_quiet >= 55) {
          return BacyVoiceEdge.endSpeech;
        }
      }
      if (!_spoken && _frames >= 600) return BacyVoiceEdge.noSpeech;
      if (_frames >= 1450) return BacyVoiceEdge.endSpeech;
    }
    return BacyVoiceEdge.continueListening;
  }
}
