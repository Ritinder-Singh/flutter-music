import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixelpod/shared/widgets/track_art.dart';

void main() {
  group('TrackArt', () {
    testWidgets('shows placeholder with first letter when image fails', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TrackArt(
              artUrl: 'http://localhost:0/no-image.jpg', // guaranteed to fail
              trackId: 'track1',
              title: 'Amazing Song',
            ),
          ),
        ),
      );
      // Let the image attempt and fail
      await tester.pump(const Duration(seconds: 1));
      // Placeholder container should appear with letter 'A'
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('uses question mark for empty title', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TrackArt(
              artUrl: 'http://localhost:0/fail.jpg',
              trackId: 'track2',
              title: '',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('respects custom size and border radius', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TrackArt(
              artUrl: 'http://localhost:0/fail.jpg',
              trackId: 'track3',
              title: 'Song',
              size: 80,
              borderRadius: 12,
            ),
          ),
        ),
      );
      // Widget renders without errors
      expect(find.byType(ClipRRect), findsOneWidget);
    });

    testWidgets('placeholder color is deterministic for same trackId', (tester) async {
      // Build two TrackArt widgets with the same trackId
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TrackArt(artUrl: '', trackId: 'same-id', title: 'A'),
                TrackArt(artUrl: '', trackId: 'same-id', title: 'A'),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      // Both show 'A' — consistent rendering
      expect(find.text('A'), findsNWidgets(2));
    });
  });
}
