import 'package:flutter_test/flutter_test.dart';
import 'package:pixelpod/core/models/sync_status.dart';

void main() {
  group('SyncStatus.fromJson', () {
    test('parses all fields', () {
      final s = SyncStatus.fromJson({
        'status': 'running',
        'simulation_mode': true,
        'ipod_connected': true,
        'ipod_mount': '/Volumes/iPod',
        'ipod_free_bytes': 1073741824, // 1 GB
        'ipod_total_bytes': 4294967296, // 4 GB
        'total': 100,
        'processed': 42,
        'progress_pct': 42.0,
        'current_track': 'Test Song',
        'added': 10,
        'skipped': 30,
        'removed': 2,
        'errors': ['error one'],
      });
      expect(s.status, 'running');
      expect(s.simulationMode, true);
      expect(s.ipodConnected, true);
      expect(s.ipodMount, '/Volumes/iPod');
      expect(s.total, 100);
      expect(s.processed, 42);
      expect(s.progressPct, 42.0);
      expect(s.added, 10);
      expect(s.errors, ['error one']);
    });

    test('uses defaults for missing fields', () {
      final s = SyncStatus.fromJson({});
      expect(s.status, 'idle');
      expect(s.simulationMode, false);
      expect(s.ipodConnected, false);
      expect(s.ipodMount, isNull);
      expect(s.errors, isEmpty);
    });
  });

  group('SyncStatus computed props', () {
    test('isRunning is true only for running status', () {
      expect(const SyncStatus(status: 'running').isRunning, true);
      expect(const SyncStatus(status: 'idle').isRunning, false);
      expect(const SyncStatus(status: 'completed').isRunning, false);
    });

    test('isDone for completed, cancelled, error', () {
      expect(const SyncStatus(status: 'completed').isDone, true);
      expect(const SyncStatus(status: 'cancelled').isDone, true);
      expect(const SyncStatus(status: 'error').isDone, true);
      expect(const SyncStatus(status: 'running').isDone, false);
    });
  });

  group('SyncStatus._formatBytes', () {
    test('formats bytes', () {
      expect(const SyncStatus(ipodFreeBytes: 0).ipodFreeFormatted, '0 B');
      expect(const SyncStatus(ipodFreeBytes: 2048).ipodFreeFormatted, '2.0 KB');
      expect(const SyncStatus(ipodFreeBytes: 5 * 1024 * 1024).ipodFreeFormatted, '5.0 MB');
      expect(const SyncStatus(ipodFreeBytes: 2 * 1024 * 1024 * 1024).ipodFreeFormatted, '2.00 GB');
    });
  });
}
