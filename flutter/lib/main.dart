import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'core/audio/audio_handler.dart';
import 'core/providers/audio_handler_provider.dart';
import 'core/providers/settings_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  late final PixelPodAudioHandler handler;
  try {
    handler = await AudioService.init<PixelPodAudioHandler>(
      builder: () => PixelPodAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.example.app.audio',
        androidNotificationChannelName: 'PixelPod',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (_) {
    // Background audio service unavailable (e.g. emulator) — fall back to
    // a plain handler so the app still launches and playback works in-app.
    handler = PixelPodAudioHandler();
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(handler),
      ],
      child: const PixelPodApp(),
    ),
  );
}
