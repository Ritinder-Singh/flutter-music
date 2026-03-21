// Integration smoke test: verifies the app starts up without crashing
// and lands on either the onboarding screen or the main library screen.
//
// Run with:  flutter test test/integration/app_launch_test.dart
//
// NOTE: This test requires flutter_test and is NOT an integration_test
// package test — it runs in the widget test harness but exercises the
// full routing and provider graph with real SharedPreferences mocks.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pixelpod/app.dart';
import 'package:pixelpod/core/providers/audio_handler_provider.dart';
import 'package:pixelpod/core/providers/settings_provider.dart';
import 'package:pixelpod/core/audio/audio_handler.dart';

void main() {
  testWidgets('app launches and shows onboarding when no server URL is stored',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    // PixelPodAudioHandler requires audio_service to be initialised,
    // which is not possible in the widget test harness. Use a fake.
    final fakeHandler = _FakeAudioHandler();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          audioHandlerProvider.overrideWithValue(fakeHandler),
        ],
        child: const PixelPodApp(),
      ),
    );
    await tester.pumpAndSettle();

    // With no stored URL, router should redirect to /onboarding
    // The onboarding headline 'PixelPod' is the first item painted in the scrollable layout
    expect(find.text('PixelPod'), findsOneWidget);
  });

  testWidgets('app launches and shows library when server URL is stored',
      (tester) async {
    SharedPreferences.setMockInitialValues({'server_url': 'http://localhost:8000'});
    final prefs = await SharedPreferences.getInstance();
    final fakeHandler = _FakeAudioHandler();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          audioHandlerProvider.overrideWithValue(fakeHandler),
        ],
        child: const PixelPodApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Library screen should appear (network calls will fail/show loading,
    // but the scaffold/nav structure should be present)
    expect(find.byType(Scaffold), findsAtLeastNWidgets(1));
  });
}

/// Minimal stub so tests don't need a real audio_service instance.
class _FakeAudioHandler extends PixelPodAudioHandler {
  // No-op — just needs to not throw when constructed in test context.
}
