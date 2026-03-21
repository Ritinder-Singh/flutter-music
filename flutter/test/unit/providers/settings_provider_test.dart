import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pixelpod/core/providers/settings_provider.dart';

void main() {
  group('ServerUrlNotifier', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Future<ProviderContainer> buildContainer({String? storedUrl}) async {
      SharedPreferences.setMockInitialValues(
        storedUrl != null ? {'server_url': storedUrl} : {},
      );
      final prefs = await SharedPreferences.getInstance();
      return ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
    }

    test('returns default URL when no stored value', () async {
      final container = await buildContainer();
      addTearDown(container.dispose);
      expect(container.read(serverUrlProvider), 'http://localhost:8000');
    });

    test('always returns build-time URL regardless of stored value', () async {
      // Server URL is configured at build time via --dart-define=SERVER_URL.
      // Stored preferences are ignored; build-time constant takes precedence.
      final container = await buildContainer(storedUrl: 'http://192.168.1.5:8000');
      addTearDown(container.dispose);
      expect(container.read(serverUrlProvider), 'http://localhost:8000');
    });

    test('setUrl writes to SharedPreferences and updates state', () async {
      final container = await buildContainer();
      addTearDown(container.dispose);

      await container.read(serverUrlProvider.notifier).setUrl('http://10.0.0.1:9000');

      expect(container.read(serverUrlProvider), 'http://10.0.0.1:9000');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('server_url'), 'http://10.0.0.1:9000');
    });
  });
}
