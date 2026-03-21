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
    _fetchStatus();
    return const SyncStatus();
  }

  Future<void> _fetchStatus() async {
    try {
      final status = await ref.read(apiClientProvider).getSyncStatus();
      state = status;
      if (status.isRunning) {
        _startFastPolling();
      } else {
        _startIdlePolling();
      }
    } catch (_) {
      // Server unreachable — keep current state, retry on next idle tick
      _startIdlePolling();
    }
  }

  // 1s polling while a sync is actively running
  void _startFastPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        final status = await ref.read(apiClientProvider).getSyncStatus();
        state = status;
        if (status.isDone) {
          _startIdlePolling();
        }
      } catch (_) {
        _startIdlePolling();
      }
    });
  }

  // 5s polling at idle — keeps iPod connection status fresh without user hitting refresh
  void _startIdlePolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final status = await ref.read(apiClientProvider).getSyncStatus();
        state = status;
        if (status.isRunning) {
          _startFastPolling();
        }
      } catch (_) {
        // Server unreachable — keep trying
      }
    });
  }

  Future<void> startSync({List<String>? playlistIds, bool dryRun = false}) async {
    try {
      await ref.read(apiClientProvider).startSync(
            playlistIds: playlistIds,
            dryRun: dryRun,
          );
      _startFastPolling();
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
