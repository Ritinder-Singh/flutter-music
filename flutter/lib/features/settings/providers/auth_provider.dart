import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/auth_status.dart';
import '../../../core/providers/api_client_provider.dart';

final authStatusProvider = FutureProvider<AuthStatus>((ref) {
  return ref.watch(apiClientProvider).getAuthStatus();
});
