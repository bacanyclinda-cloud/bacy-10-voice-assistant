import 'dart:math' show max;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:voice_assistant/support/bacy_performance.dart';
import 'package:voice_assistant/widgets/bacy_live_portrait.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android loads the built-in asset on first open', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BacyLivePortrait())),
    );
    final avatar = find.bySemanticsLabel('BACY performance avatar');
    for (var i = 0; i < 60 && avatar.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(avatar, findsOneWidget);
    expect(find.text('Choose portrait'), findsNothing);
    expect(find.byTooltip('Open memory'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('new spoken line drives the face and releases on interruption', (
    tester,
  ) async {
    final audio = await rootBundle.load('assets/qa-line.pcm');
    final samples = Uint8List.sublistView(audio);
    expect(samples.length, greaterThan(64000));
    final face = BacyPerformance();
    var jawPeak = 0.0, roundPeak = 0.0, stretchPeak = 0.0;
    var timeMs = 0;
    // Feed the same 16 kHz PCM format the live remote-track callback receives.
    // Interrupt midway through voiced audio, with samples left in the line.
    for (var i = 0; i + 640 <= samples.length; i += 640) {
      timeMs += 20;
      face.acceptAudio(Uint8List.sublistView(samples, i, i + 640), timeMs);
      face.advance(timeMs, listening: false, thinking: false, speaking: true);
      jawPeak = max(jawPeak, face.jaw);
      roundPeak = max(roundPeak, face.round);
      stretchPeak = max(stretchPeak, face.stretch);
      if (i > samples.length ~/ 2 && face.jaw > .2) break;
    }
    expect(jawPeak, greaterThan(.2));
    expect(roundPeak, greaterThan(.01));
    expect(stretchPeak, greaterThan(.01));
    expect(timeMs * 32, lessThan(samples.length));
    var maxNod = 0.0;
    for (var i = 0; i < 60; i++) {
      timeMs += 16;
      face.advance(timeMs, listening: true, thinking: false, speaking: false);
      expect([face.jaw, face.round, face.stretch], [0, 0, 0]);
      maxNod = max(maxNod, face.nod.abs());
    }
    expect(maxNod, greaterThan(0));
  });
}
