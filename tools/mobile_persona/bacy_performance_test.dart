import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:voice_assistant/support/bacy_performance.dart';

Uint8List tone(int hz) {
  final bytes = ByteData(640);
  for (var i = 0; i < 320; i++) {
    bytes.setInt16(i * 2, (sin(2 * pi * hz * i / 16000) * 5000).round(),
      Endian.little);
  }
  return bytes.buffer.asUint8List();
}

void main() {
  test('equal loudness with different spectra produces different mouth shapes', () {
    final rounded = BacyPerformance();
    final stretched = BacyPerformance();
    for (var now = 20; now <= 180; now += 20) {
      rounded.acceptAudio(tone(430), now);
      stretched.acceptAudio(tone(2700), now);
      rounded.advance(now, listening: false, thinking: false, speaking: true);
      stretched.advance(now, listening: false, thinking: false, speaking: true);
    }
    expect(rounded.round, greaterThan(.5));
    expect(rounded.round, greaterThan(stretched.round));
    expect(stretched.stretch, greaterThan(.5));
    expect(stretched.stretch, greaterThan(rounded.stretch));
    stretched.advance(200, listening: true, thinking: false, speaking: false);
    expect(stretched.jaw, 0);
    expect(stretched.stretch, 0);
  });

  test('live silence and a stale stream both relax the mouth', () {
    final face = BacyPerformance();
    face.acceptAudio(tone(1450), 100);
    face.advance(100, listening: false, thinking: false, speaking: true);
    expect(face.jaw, greaterThan(.5));
    for (var now = 120; now <= 240; now += 20) {
      face.acceptAudio(Uint8List(640), now);
      face.advance(now, listening: false, thinking: false, speaking: true);
    }
    expect(face.jaw, lessThan(.05));
    face.acceptAudio(tone(1450), 260);
    face.advance(260, listening: false, thinking: false, speaking: true);
    expect(face.jaw, greaterThan(.2));
    for (var now = 280; now <= 480; now += 20) {
      face.advance(now, listening: false, thinking: false, speaking: true);
    }
    expect(face.jaw, lessThan(.03));
  });

  test('listening and thinking affect eyes and head independently of the mouth', () {
    final face = BacyPerformance(random: Random(12));
    for (var now = 20; now < 700; now += 20) {
      face.advance(now, listening: true, thinking: false, speaking: false);
    }
    expect(face.nod, greaterThan(.003));
    expect(face.tilt.abs(), greaterThan(.005));
    expect(face.jaw, 0);
    for (var now = 700; now <= 1100; now += 20) {
      face.advance(now, listening: false, thinking: true, speaking: false);
    }
    expect(face.gazeX.abs(), greaterThan(.4));
    face.advance(1120, listening: false, thinking: true, speaking: false,
      reduceMotion: true);
    expect(face.gazeX, 0);
    expect(face.tilt, 0);
  });
}
