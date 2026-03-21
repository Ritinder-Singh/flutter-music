// UI screenshot tests — generates golden PNGs that are archived as CI artifacts
// and linked in build notification emails.
//
// Run normally   : flutter test test/widget/screenshot_test.dart
// Regenerate PNGs: flutter test --update-goldens test/widget/screenshot_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pixelpod/core/models/track.dart';
import 'package:pixelpod/core/providers/settings_provider.dart';
import 'package:pixelpod/features/auth/screens/login_screen.dart';
import 'package:pixelpod/features/library/widgets/track_tile.dart';
import 'package:pixelpod/features/player/providers/player_provider.dart';

// Tracks used for screenshot fixtures
const _tracks = [
  Track(
    id: '1',
    title: 'Blinding Lights',
    artist: 'The Weeknd',
    album: 'After Hours',
    duration: 200.0,
    filePath: '/music/blinding_lights.mp3',
    format: 'mp3',
    trackNumber: 1,
    year: 2019,
  ),
  Track(
    id: '2',
    title: 'Levitating',
    artist: 'Dua Lipa',
    album: 'Future Nostalgia',
    duration: 203.0,
    filePath: '/music/levitating.mp3',
    format: 'mp3',
    trackNumber: 3,
    year: 2020,
  ),
  Track(
    id: '3',
    title: 'Stay',
    artist: 'Kid LAROI & Justin Bieber',
    album: 'F*CK LOVE 3',
    duration: 141.0,
    filePath: '/music/stay.mp3',
    format: 'mp3',
    trackNumber: 5,
    year: 2021,
  ),
];

Future<List<Override>> _baseOverrides() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return [
    sharedPreferencesProvider.overrideWithValue(prefs),
    playerProvider.overrideWith(() => _FakePlayer(null)),
  ];
}

void main() {
  testWidgets('screenshot: login screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/01_login_screen.png'),
    );
  });

  testWidgets('screenshot: track list', (tester) async {
    final overrides = await _baseOverrides();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            appBar: AppBar(title: const Text('Library')),
            body: ListView(
              children: _tracks
                  .map((t) => TrackTile(track: t))
                  .toList(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/02_library_track_list.png'),
    );
  });

  testWidgets('screenshot: track playing (highlighted)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playerProvider.overrideWith(() => _FakePlayer(_tracks[0])),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            appBar: AppBar(title: const Text('Library')),
            body: ListView(
              children: _tracks.map((t) => TrackTile(track: t)).toList(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/03_library_playing.png'),
    );
  });
}

class _FakePlayer extends PlayerNotifier {
  final Track? _current;
  _FakePlayer(this._current);

  @override
  PlayerState build() {
    if (_current == null) return const PlayerState();
    return PlayerState(currentTrack: _current, queue: _tracks.toList());
  }
}
