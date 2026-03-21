import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import 'settings_provider.dart';
import '../../features/auth/providers/auth_token_provider.dart';

// Rebuilds automatically when the server URL or auth token changes
final apiClientProvider = Provider<ApiClient>((ref) {
  final url = ref.watch(serverUrlProvider);
  // Watch auth state so the client rebuilds when the token changes
  ref.watch(authTokenProvider);

  return ApiClient(
    url,
    getToken: () => ref.read(authTokenProvider).valueOrNull,
    onUnauthorized: () => ref.read(authTokenProvider.notifier).logout(),
  );
});
