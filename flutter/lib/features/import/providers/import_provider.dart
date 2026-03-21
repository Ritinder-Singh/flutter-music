import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/import_job.dart';
import '../../../core/providers/api_client_provider.dart';

final importQueueProvider =
    AsyncNotifierProvider<ImportQueueNotifier, ImportQueueResponse>(ImportQueueNotifier.new);

class ImportQueueNotifier extends AsyncNotifier<ImportQueueResponse> {
  @override
  Future<ImportQueueResponse> build() async {
    return ref.read(apiClientProvider).getImportQueue();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(apiClientProvider).getImportQueue());
  }

  Future<void> importUrl(String url) async {
    await ref.read(apiClientProvider).importPlaylist(url);
    await refresh();
  }

  Future<void> cancel(String jobId) async {
    await ref.read(apiClientProvider).cancelImport(jobId);
    await refresh();
  }

  Future<void> review(String jobId, String itemId, {required bool accept}) async {
    await ref.read(apiClientProvider).reviewDownload(jobId, itemId, accept: accept);
    await refresh();
  }
}
