import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Injected in main() via ProviderScope overrides
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

// Server URL is set at build time:
//   flutter build apk --dart-define=SERVER_URL=http://192.168.1.10:8000
// Falls back to localhost for development.
const _kBuildTimeUrl = String.fromEnvironment(
  'SERVER_URL',
  defaultValue: 'http://localhost:8000',
);

final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(ServerUrlNotifier.new);

class ServerUrlNotifier extends Notifier<String> {
  static const _key = 'server_url';

  @override
  String build() {
    // Build-time URL takes precedence over any stored value.
    return _kBuildTimeUrl;
  }

  // Kept for internal use (e.g. tests), but no longer exposed in the UI.
  Future<void> setUrl(String url) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_key, url);
    state = url;
  }
}
