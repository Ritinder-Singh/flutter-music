import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/storage_info.dart';
import '../../../core/providers/api_client_provider.dart';

final storageProvider = FutureProvider<StorageInfo>((ref) {
  return ref.watch(apiClientProvider).getStorage();
});
