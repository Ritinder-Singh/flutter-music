import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../audio/audio_handler.dart';

// Injected in main() via ProviderScope overrides after AudioService.init()
final audioHandlerProvider = Provider<PixelPodAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});
