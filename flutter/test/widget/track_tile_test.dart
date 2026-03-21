import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pixelpod/core/models/track.dart';
import 'package:pixelpod/core/providers/settings_provider.dart';
import 'package:pixelpod/features/player/providers/player_provider.dart';
import 'package:pixelpod/features/library/widgets/track_tile.dart';

const _track = Track(
  id: 'id1',
  title: 'My Song',
  artist: 'My Artist',
  album: 'My Album',
  duration: 195.0, // 3:15
  filePath: '/path/song.mp3',
  format: 'mp3',
  trackNumber: 2,
  year: 2023,
);

void main() {
  Future<List<Override>> buildOverrides() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return [
      sharedPreferencesProvider.overrideWithValue(prefs),
      playerProvider.overrideWith(() => _FakePlayerNotifier(null)),
    ];
  }

  testWidgets('displays title, artist, album and duration', (tester) async {
    final overrides = await buildOverrides();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(
          home: Scaffold(body: TrackTile(track: _track)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('My Song'), findsOneWidget);
    expect(find.text('My Artist · My Album'), findsOneWidget);
    expect(find.text('3:15'), findsOneWidget);
  });

  testWidgets('title is highlighted when track is current', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playerProvider.overrideWith(() => _FakePlayerNotifier(_track)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: TrackTile(track: _track)),
        ),
      ),
    );
    await tester.pump();
    final titleWidget = tester.widget<Text>(find.text('My Song'));
    expect(titleWidget.style?.color, const Color(0xFFFF9500));
    expect(titleWidget.style?.fontWeight, FontWeight.w700);
  });

  testWidgets('calls onTap callback when provided', (tester) async {
    final overrides = await buildOverrides();
    var tapped = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          home: Scaffold(
            body: TrackTile(
              track: _track,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(ListTile));
    expect(tapped, true);
  });
}

class _FakePlayerNotifier extends PlayerNotifier {
  final Track? _currentTrack;
  _FakePlayerNotifier(this._currentTrack);

  @override
  PlayerState build() {
    if (_currentTrack == null) return const PlayerState();
    return PlayerState(currentTrack: _currentTrack, queue: [_currentTrack]);
  }
}
