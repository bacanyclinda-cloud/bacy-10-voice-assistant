import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:voice_assistant/support/bacy_performance.dart';

Uint8List tone(int hz) {
  final bytes = ByteData(640);
  for (var i = 0; i < 320; i++) {
    bytes.setInt16(
      i * 2,
      (sin(2 * pi * hz * i / 16000) * 5000).round(),
      Endian.little,
    );
  }
  return bytes.buffer.asUint8List();
}

void main() {
  test(
    'equal loudness with different spectra produces different mouth shapes',
    () {
      final rounded = BacyPerformance();
      final stretched = BacyPerformance();
      for (var now = 20; now <= 180; now += 20) {
        rounded.acceptAudio(tone(430), now);
        stretched.acceptAudio(tone(2700), now);
        rounded.advance(now, listening: false, thinking: false, speaking: true);
        stretched.advance(
          now,
          listening: false,
          thinking: false,
          speaking: true,
        );
      }
      expect(rounded.round, greaterThan(.5));
      expect(rounded.round, greaterThan(stretched.round));
      expect(stretched.stretch, greaterThan(.5));
      expect(stretched.stretch, greaterThan(rounded.stretch));
      stretched.advance(200, listening: true, thinking: false, speaking: false);
      expect(stretched.jaw, 0);
      expect(stretched.stretch, 0);
    },
  );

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

  test(
    'voiced pitch adds a restrained visual accent without changing the voice',
    () {
      final face = BacyPerformance();
      void frame(int hz, int now) {
        face.acceptAudio(tone(hz), now);
        face.advance(now, listening: false, thinking: false, speaking: true);
      }

      for (var now = 20; now <= 180; now += 20) {
        frame(120, now);
      }
      final neutralBrow = face.brow;
      expect(face.speechPitchHz, closeTo(120, 4));
      for (var now = 200; now <= 280; now += 20) {
        frame(165, now);
      }
      expect(face.speechPitchHz, closeTo(165, 5));
      expect(face.brow, greaterThan(neutralBrow + .025));
      expect(face.brow, lessThan(.3));
      face.advance(300, listening: true, thinking: false, speaking: false);
      expect(face.speechPitchHz, isNull);
      expect(face.jaw, 0);
    },
  );

  test(
    'a phrase moves the shoulders and chest, then settles on interruption',
    () {
      final face = BacyPerformance();
      for (var now = 20; now <= 500; now += 20) {
        face.acceptAudio(tone(1450), now);
        face.advance(now, listening: false, thinking: false, speaking: true);
      }
      expect(face.lean, greaterThan(.015));
      expect(face.shoulderTurn.abs(), greaterThan(.05));
      face.advance(520, listening: true, thinking: false, speaking: false);
      expect(face.jaw, 0);
      for (var now = 540; now <= 2200; now += 20) {
        face.advance(now, listening: true, thinking: false, speaking: false);
      }
      expect(face.lean.abs(), lessThan(.005));
      expect(face.shoulderTurn.abs(), lessThan(.01));
    },
  );

  test('partial or empty PCM chunks cannot keep stale articulation alive', () {
    final face = BacyPerformance();
    face.acceptAudio(tone(1450), 20);
    face.advance(20, listening: false, thinking: false, speaking: true);
    expect(face.jaw, greaterThan(0));
    for (var now = 40; now <= 300; now += 20) {
      face.acceptAudio(Uint8List(now % 40 == 0 ? 2 : 0), now);
      face.advance(now, listening: false, thinking: false, speaking: true);
    }
    expect(face.jaw, lessThan(.03));
    expect(face.speechPitchHz, isNull);
  });

  test(
    'listening and thinking affect eyes and head independently of the mouth',
    () {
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
      face.advance(
        1120,
        listening: false,
        thinking: true,
        speaking: false,
        reduceMotion: true,
      );
      expect(face.gazeX, 0);
      expect(face.tilt, 0);
    },
  );
  test('sustained listening acknowledges again without opening the mouth', () {
    final face = BacyPerformance(random: Random(12));
    var lateNod = 0.0;
    for (var now = 20; now <= 11000; now += 20) {
      face.advance(now, listening: true, thinking: false, speaking: false);
      expect(face.jaw, 0);
      if (now > 5000) lateNod = max(lateNod, face.nod);
    }
    expect(lateNod, greaterThan(.003));
    for (var now = 11020; now <= 13000; now += 20) {
      face.advance(now, listening: false, thinking: false, speaking: false);
    }
    expect(face.nod.abs(), lessThan(.001));
  });

}
