import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/settings_provider.dart';

final authTokenProvider =
    AsyncNotifierProvider<AuthTokenNotifier, String?>(AuthTokenNotifier.new);

class AuthTokenNotifier extends AsyncNotifier<String?> {
  static const _key = 'auth_token';

  @override
  Future<String?> build() async {
    final prefs = ref.read(sharedPreferencesProvider);
    return prefs.getString(_key);
  }

  Future<void> setToken(String token) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_key, token);
    state = AsyncData(token);
  }

  Future<void> logout() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_key);
    state = const AsyncData(null);
  }
}
