import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pixelpod/core/models/track.dart';
import 'package:pixelpod/core/providers/settings_provider.dart';
import 'package:pixelpod/features/player/providers/player_provider.dart';
import 'package:pixelpod/features/player/widgets/mini_player.dart';

void main() {
  const fakeTrack = Track(
    id: 'fake-id',
    title: 'Test Track',
    artist: 'Test Artist',
    album: 'Test Album',
    duration: 120.0,
    filePath: '/fake/path.mp3',
    format: 'mp3',
  );

  Future<List<Override>> buildOverrides({Track? currentTrack}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return [
      sharedPreferencesProvider.overrideWithValue(prefs),
      playerProvider.overrideWith(() => _FakePlayerNotifier(currentTrack)),
    ];
  }

  testWidgets('is invisible when no track is playing', (tester) async {
    final overrides = await buildOverrides();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(home: Scaffold(body: MiniPlayer())),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(SizedBox), findsAtLeastNWidgets(1));
  });

  testWidgets('shows track title and controls when track is set', (tester) async {
    final overrides = await buildOverrides(currentTrack: fakeTrack);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(home: Scaffold(body: MiniPlayer())),
      ),
    );
    await tester.pump();
    expect(find.text('Test Track'), findsOneWidget);
    expect(find.text('Test Artist'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });
}

class _FakePlayerNotifier extends PlayerNotifier {
  final Track? _currentTrack;
  _FakePlayerNotifier(this._currentTrack);

  @override
  PlayerState build() {
    // Bypass all audio handler setup by returning state directly
    if (_currentTrack == null) return const PlayerState();
    return PlayerState(
      currentTrack: _currentTrack,
      queue: [_currentTrack],
    );
  }
}
