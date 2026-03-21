import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/sync_status.dart';
import '../../../core/providers/api_client_provider.dart';

final syncProvider = NotifierProvider<SyncNotifier, SyncStatus>(SyncNotifier.new);

class SyncNotifier extends Notifier<SyncStatus> {
  Timer? _pollTimer;

  @override
  SyncStatus build() {
    ref.onDispose(() => _pollTimer?.cancel());
    // Fetch initial status
    _fetchStatus();
    return const SyncStatus();
  }

  Future<void> _fetchStatus() async {
    try {
      final client = ref.read(apiClientProvider);
      final status = await client.getSyncStatus();
      state = status;
      // Keep polling while a sync is running
      if (status.isRunning) {
        _startPolling();
      }
    } catch (_) {
      // Server unreachable — keep idle state
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        final status = await ref.read(apiClientProvider).getSyncStatus();
        state = status;
        if (status.isDone) {
          _pollTimer?.cancel();
          _pollTimer = null;
        }
      } catch (_) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    });
  }

  Future<void> startSync({List<String>? playlistIds, bool dryRun = false}) async {
    try {
      await ref.read(apiClientProvider).startSync(
            playlistIds: playlistIds,
            dryRun: dryRun,
          );
      _startPolling();
    } catch (e) {
      state = SyncStatus(status: 'error', errors: [e.toString()]);
    }
  }

  Future<void> cancelSync() async {
    try {
      await ref.read(apiClientProvider).cancelSync();
    } catch (_) {}
  }

  Future<void> refresh() => _fetchStatus();
}
