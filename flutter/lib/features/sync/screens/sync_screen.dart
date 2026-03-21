import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/sync_status.dart';
import '../../../features/playlists/providers/playlists_provider.dart';
import '../providers/sync_provider.dart';

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  final Set<String> _selectedPlaylistIds = {};
  bool _syncAll = true;
  bool _dryRun = false;

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncProvider);
    final playlists = ref.watch(playlistsProvider).valueOrNull ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh iPod status',
            onPressed: () => ref.read(syncProvider.notifier).refresh(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── iPod Status Card ──────────────────────────────────────────────
          _iPodStatusCard(sync),
          const SizedBox(height: 16),

          if (sync.isRunning) ...[
            // ── Active Sync Progress ─────────────────────────────────────────
            _syncProgressCard(sync),
          ] else if (sync.isDone && sync.status != 'idle') ...[
            // ── Results Card ─────────────────────────────────────────────────
            _syncResultsCard(sync),
            const SizedBox(height: 16),
          ],

          if (!sync.isRunning) ...[
            // ── Sync Scope ───────────────────────────────────────────────────
            _syncScopeCard(playlists.map((p) => (id: p.id, name: p.name)).toList()),
            const SizedBox(height: 16),

            // ── Dry Run Toggle ────────────────────────────────────────────────
            SwitchListTile(
              tileColor: const Color(0xFF1C1C1E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              title: const Text('Simulation mode'),
              subtitle: const Text('Preview sync without writing to iPod'),
              value: _dryRun,
              onChanged: (v) => setState(() => _dryRun = v),
            ),
            const SizedBox(height: 24),

            // ── Start Button ──────────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: sync.ipodConnected || _dryRun ? _startSync : null,
                icon: const Icon(Icons.sync),
                label: Text(_dryRun ? 'Run Simulation' : 'Sync to iPod'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF9500),
                  foregroundColor: Colors.black,
                ),
              ),
            ),
            if (!sync.ipodConnected && !_dryRun) ...[
              const SizedBox(height: 8),
              const Text(
                'Connect your iPod or enable Simulation mode to sync.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _iPodStatusCard(SyncStatus sync) {
    final connected = sync.ipodConnected;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: connected ? const Color(0xFFFF9500) : Colors.grey.shade800,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: connected
                  ? const Color(0xFFFF9500).withAlpha(30)
                  : Colors.grey.shade900,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.album,
              color: connected ? const Color(0xFFFF9500) : Colors.grey,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  connected ? 'iPod Connected' : 'No iPod Found',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: connected ? Colors.white : Colors.grey,
                  ),
                ),
                if (connected && sync.ipodMount != null)
                  Text(
                    sync.ipodMount!,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                if (connected && sync.ipodTotalBytes > 0)
                  Text(
                    '${sync.ipodFreeFormatted} free of ${sync.ipodTotalFormatted}',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                if (!connected)
                  const Text(
                    'Connect via USB or enable Simulation mode',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _syncProgressCard(SyncStatus sync) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sync.simulationMode ? 'Simulating…' : 'Syncing…',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
              Text(
                '${sync.processed} / ${sync.total}',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: sync.total > 0 ? sync.processed / sync.total : null,
              backgroundColor: Colors.grey.shade800,
              valueColor: const AlwaysStoppedAnimation(Color(0xFFFF9500)),
              minHeight: 6,
            ),
          ),
          if (sync.currentTrack.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              sync.currentTrack,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => ref.read(syncProvider.notifier).cancelSync(),
              icon: const Icon(Icons.stop),
              label: const Text('Cancel'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _syncResultsCard(SyncStatus sync) {
    final isError = sync.status == 'error';
    final isCancelled = sync.status == 'cancelled';
    final color = isError
        ? Colors.red
        : isCancelled
            ? Colors.orange
            : const Color(0xFF30D158); // green

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(80), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline
                    : isCancelled
                        ? Icons.cancel_outlined
                        : Icons.check_circle_outline,
                color: color,
              ),
              const SizedBox(width: 8),
              Text(
                isError
                    ? 'Sync failed'
                    : isCancelled
                        ? 'Sync cancelled'
                        : sync.simulationMode
                            ? 'Simulation complete'
                            : 'Sync complete',
                style: TextStyle(fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _statRow('Added', sync.added, Icons.add_circle_outline, Colors.green),
          _statRow('Skipped', sync.skipped, Icons.skip_next_outlined, Colors.grey),
          if (sync.removed > 0)
            _statRow('Removed', sync.removed, Icons.remove_circle_outline, Colors.orange),
          if (sync.errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${sync.errors.length} error(s):',
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
            ...sync.errors.take(3).map((e) => Text(
                  '• $e',
                  style: const TextStyle(color: Colors.red, fontSize: 11),
                )),
          ],
        ],
      ),
    );
  }

  Widget _statRow(String label, int value, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text('$value', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _syncScopeCard(List<({String id, String name})> playlists) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WHAT TO SYNC',
          style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(12),
          ),
          child: RadioGroup<bool>(
            groupValue: _syncAll,
            onChanged: (v) {
              if (v != null) setState(() => _syncAll = v);
            },
            child: Column(
            children: [
              RadioListTile<bool>(
                title: const Text('Entire library'),
                value: true,
                activeColor: const Color(0xFFFF9500),
              ),
              const Divider(height: 1, indent: 16),
              AbsorbPointer(
                absorbing: playlists.isEmpty,
                child: RadioListTile<bool>(
                  title: Text(
                    'Selected playlists',
                    style: TextStyle(
                      color: playlists.isEmpty ? Colors.grey : null,
                    ),
                  ),
                  value: false,
                  activeColor: const Color(0xFFFF9500),
                ),
              ),
              if (!_syncAll && playlists.isNotEmpty) ...[
                const Divider(height: 1, indent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: playlists.map((p) {
                      final selected = _selectedPlaylistIds.contains(p.id);
                      return FilterChip(
                        label: Text(p.name),
                        selected: selected,
                        selectedColor: const Color(0xFFFF9500).withAlpha(50),
                        checkmarkColor: const Color(0xFFFF9500),
                        onSelected: (v) => setState(() {
                          if (v) {
                            _selectedPlaylistIds.add(p.id);
                          } else {
                            _selectedPlaylistIds.remove(p.id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
          ),
        ),
      ],
    );
  }

  void _startSync() {
    final ids = _syncAll ? null : _selectedPlaylistIds.toList();
    if (!_syncAll && (ids == null || ids.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one playlist to sync')),
      );
      return;
    }
    ref.read(syncProvider.notifier).startSync(playlistIds: ids, dryRun: _dryRun);
  }
}
