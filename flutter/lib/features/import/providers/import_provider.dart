import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/import_job.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../playlists/providers/playlists_provider.dart';

final importQueueProvider =
    AsyncNotifierProvider<ImportQueueNotifier, ImportQueueResponse>(ImportQueueNotifier.new);

class ImportQueueNotifier extends AsyncNotifier<ImportQueueResponse> {
  Timer? _pollTimer;

  @override
  Future<ImportQueueResponse> build() async {
    ref.onDispose(() => _pollTimer?.cancel());
    final response = await ref.read(apiClientProvider).getImportQueue();
    _schedulePolling(response);
    return response;
  }

  // ── Polling ───────────────────────────────────────────────────────────────

  bool _hasActiveJobs(ImportQueueResponse r) => r.jobs.any(
        (j) => j.status == QueueStatus.running || j.status == QueueStatus.pending,
      );

  void _schedulePolling(ImportQueueResponse response) {
    if (_hasActiveJobs(response)) {
      _startPolling();
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  void _startPolling() {
    if (_pollTimer?.isActive == true) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        final response = await ref.read(apiClientProvider).getImportQueue();
        final previous = state.valueOrNull;
        state = AsyncData(response);
        if (_anyJobJustCompleted(previous, response)) {
          ref.invalidate(playlistsProvider);
        }
        if (!_hasActiveJobs(response)) {
          _pollTimer?.cancel();
          _pollTimer = null;
        }
      } catch (_) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    });
  }

  bool _anyJobJustCompleted(ImportQueueResponse? previous, ImportQueueResponse current) {
    if (previous == null) return false;
    for (final job in current.jobs) {
      if (job.status != QueueStatus.completed) continue;
      final wasRunning = previous.jobs.any(
        (j) => j.id == job.id && j.status == QueueStatus.running,
      );
      if (wasRunning) return true;
    }
    return false;
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(apiClientProvider).getImportQueue());
    state.whenData(_schedulePolling);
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
