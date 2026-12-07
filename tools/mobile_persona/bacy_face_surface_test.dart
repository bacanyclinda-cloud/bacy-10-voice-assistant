import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:voice_assistant/support/bacy_face_surface.dart';
import 'package:voice_assistant/support/bacy_performance.dart';

Uint8List fixture({int version = 1, double depth = .17}) {
  final payload = utf8.encode(
    jsonEncode({
      'version': version,
      'anchors': BacyFaceRig.generic.anchors.map((p) => [p.x, p.y]).toList(),
      'depth': List.filled(BacyFaceRig.count, depth),
    }),
  );
  final bytes = Uint8List(45 + payload.length);
  final header = ByteData.sublistView(bytes)
    ..setUint32(0, 0x89504e47)
    ..setUint32(4, 0x0d0a1a0a)
    ..setUint32(8, 13)
    ..setUint32(12, 0x49484452)
    ..setUint32(33, payload.length)
    ..setUint32(37, BacyFaceRig.chunkId);
  bytes.setRange(41, 41 + payload.length, payload);
  expect(header.getUint32(33), payload.length);
  return bytes;
}

void main() {
  test(
    'accepts a bounded fitted surface and rejects bad or truncated profiles',
    () {
      final bytes = fixture();
      expect(BacyFaceRig.fromPng(bytes)?.depth.first, .17);
      expect(BacyFaceRig.fromPng(fixture(version: 2)), isNull);
      expect(BacyFaceRig.fromPng(fixture(depth: -.9)), isNull);
      expect(BacyFaceRig.fromPng(Uint8List.sublistView(bytes, 0, 52)), isNull);
    },
  );

  test('head turns use actual depth while image boundaries stay anchored', () {
    final engine = BacyPerformance()..yaw = .13;
    final shallow = BacyFaceSurface(
      BacyFaceRig.fromPng(fixture(depth: .03))!,
      .8,
    )..project(engine.pose);
    final deep = BacyFaceSurface(BacyFaceRig.fromPng(fixture(depth: .18))!, .8)
      ..project(engine.pose);
    final nose = (16 * (BacyFaceRig.columns + 1) + 15) * 2;
    expect(deep.vertices[nose] - shallow.vertices[nose], greaterThan(.015));
    expect(deep.vertices[0], closeTo(0, .000001));
    expect(deep.vertices.last, closeTo(1, .000001));
  });

  test('breath moves the shirt but leaves the eyes and frame anchored', () {
    final renderer = BacyFaceSurface(BacyFaceRig.generic, .8);
    final face = BacyPerformance();
    renderer.project(face.pose);
    final neutral = Float32List.fromList(renderer.vertices);
    face.breath = .006;
    renderer.project(face.pose);
    final eyeY = (15 * (BacyFaceRig.columns + 1) + 11) * 2 + 1;
    final shoulderY = (34 * (BacyFaceRig.columns + 1) + 8) * 2 + 1;
    expect(renderer.vertices[eyeY], closeTo(neutral[eyeY], .000001));
    expect(
      neutral[shoulderY] - renderer.vertices[shoulderY],
      greaterThan(.0007),
    );
    expect(renderer.vertices.last, closeTo(neutral.last, .000001));
  });

  test('mouth aperture follows jaw independently of brow and eye closure', () {
    final engine = BacyPerformance();
    final renderer = BacyFaceSurface(BacyFaceRig.generic, .8);
    final neutral = renderer.aperture(engine.pose);
    engine.blinkLeft = .9;
    engine.brow = .5;
    expect(renderer.aperture(engine.pose), neutral);
    engine.jaw = .8;
    expect(
      renderer.aperture(engine.pose)[3].y - neutral[3].y,
      greaterThan(.025),
    );
  });

  test('assistant delivery cues drive cheek and smile before fading', () {
    final engine = BacyPerformance()..setDelivery('Haha, good one.', 20);
    for (var t = 20; t <= 650; t += 20) {
      engine.advance(t, listening: false, thinking: false, speaking: true);
    }
    expect(engine.smile, greaterThan(.5));
    expect(engine.cheek, greaterThan(.18));
    engine.setDelivery('Jokes aside, this is important.', 660);
    for (var t = 660; t <= 1250; t += 20) {
      engine.advance(t, listening: false, thinking: false, speaking: true);
    }
    expect(engine.smile, lessThan(.05));
    expect(engine.squint, greaterThan(.2));
  });
  test(
    'a direct expression request eases in and releases, even during silence',
    () {
      final engine = BacyPerformance();
      expect(
        engine.requestExpression('Do not show an angry face.', 0),
        isFalse,
      );
      expect(
        engine.requestExpression('Can you show an angry face?', 0),
        isTrue,
      );
      for (var t = 20; t <= 660; t += 20) {
        engine.advance(t, listening: false, thinking: false, speaking: false);
      }
      expect(engine.anger, greaterThan(.75));
      expect(engine.squint, greaterThan(.4));
      for (var t = 680; t <= 2750; t += 20) {
        engine.advance(t, listening: false, thinking: false, speaking: false);
      }
      expect(engine.anger, lessThan(.02));
    },
  );
}
