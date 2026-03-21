import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixelpod/shared/widgets/animated_waveform.dart';

void main() {
  group('AnimatedWaveform', () {
    testWidgets('renders without error when not playing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 40,
              child: AnimatedWaveform(isPlaying: false),
            ),
          ),
        ),
      );
      expect(find.byType(AnimatedWaveform), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders without error when playing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 40,
              child: AnimatedWaveform(isPlaying: true),
            ),
          ),
        ),
      );
      // Pump a few frames to let animation run
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AnimatedWaveform), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('switches from paused to playing without error', (tester) async {
      bool isPlaying = false;
      late StateSetter setState;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setStateInner) {
              setState = setStateInner;
              return SizedBox(
                width: 200,
                height: 40,
                child: AnimatedWaveform(isPlaying: isPlaying),
              );
            },
          ),
        ),
      );

      setState(() => isPlaying = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
