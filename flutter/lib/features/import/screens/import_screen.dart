import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/import_job.dart';
import '../providers/import_provider.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _urlController = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    setState(() => _importing = true);
    try {
      await ref.read(importQueueProvider.notifier).importUrl(url);
      _urlController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Import job queued')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Import failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(importQueueProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Import'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(importQueueProvider.notifier).refresh(),
          ),
        ],
      ),
      body: Column(
        children: [
          // URL input
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    decoration: const InputDecoration(
                      hintText: 'Paste Spotify / YouTube Music / Apple Music URL',
                      prefixIcon: Icon(Icons.link),
                    ),
                    keyboardType: TextInputType.url,
                    onSubmitted: (_) => _import(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _importing ? null : _import,
                  child: _importing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.download),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Queue
          Expanded(
            child: queue.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.grey),
                    const SizedBox(height: 8),
                    Text(e.toString(),
                        style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => ref.read(importQueueProvider.notifier).refresh(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (response) {
                if (response.jobs.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.queue_music_outlined, size: 48, color: Colors.grey),
                        SizedBox(height: 12),
                        Text('No import jobs yet',
                            style: TextStyle(color: Colors.grey)),
                        SizedBox(height: 4),
                        Text('Paste a playlist URL above to start',
                            style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.read(importQueueProvider.notifier).refresh(),
                  child: ListView.builder(
                    itemCount: response.jobs.length,
                    itemBuilder: (_, i) => _JobCard(job: response.jobs[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _JobCard extends ConsumerWidget {
  final ImportJob job;
  const _JobCard({required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(job.playlistName,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                _StatusChip(status: job.status),
                if (job.status == QueueStatus.running ||
                    job.status == QueueStatus.pending)
                  IconButton(
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    tooltip: 'Cancel',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () =>
                        ref.read(importQueueProvider.notifier).cancel(job.id),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _serviceLabel(job.service),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 8),
            // Stats row
            Wrap(
              spacing: 8,
              children: [
                if (job.confirmed > 0) _StatBadge('${job.confirmed} added', Colors.green),
                if (job.needsReview > 0)
                  _StatBadge('${job.needsReview} review', Colors.orange),
                if (job.failed > 0) _StatBadge('${job.failed} failed', Colors.red),
                if (job.pending > 0) _StatBadge('${job.pending} pending', Colors.grey),
              ],
            ),
            // Review items
            if (job.needsReview > 0) ...[
              const SizedBox(height: 8),
              const Text('Needs review:',
                  style: TextStyle(fontSize: 12, color: Colors.orange)),
              ...job.items
                  .where((i) => i.status == DownloadItemStatus.needsReview)
                  .map((item) => _ReviewItem(jobId: job.id, item: item)),
            ],
          ],
        ),
      ),
    );
  }

  String _serviceLabel(String service) => switch (service) {
        'spotify' => 'Spotify',
        'youtube_music' => 'YouTube Music',
        'apple_music' => 'Apple Music',
        _ => service,
      };
}

class _ReviewItem extends ConsumerWidget {
  final String jobId;
  final DownloadItem item;
  const _ReviewItem({required this.jobId, required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${item.title} — ${item.artist}',
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (item.confidenceScore != null)
                  Text(
                    'Confidence: ${(item.confidenceScore! * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => ref
                .read(importQueueProvider.notifier)
                .review(jobId, item.id, accept: true),
            child: const Text('Accept', style: TextStyle(color: Colors.green)),
          ),
          TextButton(
            onPressed: () => ref
                .read(importQueueProvider.notifier)
                .review(jobId, item.id, accept: false),
            child: const Text('Reject', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final QueueStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      QueueStatus.pending => ('Pending', Colors.grey),
      QueueStatus.running => ('Running', const Color(0xFFFF9500)),
      QueueStatus.completed => ('Done', Colors.green),
      QueueStatus.failed => ('Failed', Colors.red),
      QueueStatus.cancelled => ('Cancelled', Colors.grey),
    };
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(38),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(128)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11)),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _StatBadge(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withAlpha(38),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: TextStyle(color: color, fontSize: 11)),
      );
}
