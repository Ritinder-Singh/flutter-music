import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import 'settings_provider.dart';

// Rebuilds automatically when the server URL changes
final apiClientProvider = Provider<ApiClient>((ref) {
  final url = ref.watch(serverUrlProvider);
  return ApiClient(url);
});
