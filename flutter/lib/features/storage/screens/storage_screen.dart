import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/storage_info.dart';
import '../providers/storage_provider.dart';

class StorageScreen extends ConsumerWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(storageProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(storageProvider),
          ),
        ],
      ),
      body: storage.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(e.toString(),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => ref.invalidate(storageProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (info) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SectionLabel('Raspberry Pi'),
            const SizedBox(height: 8),
            _StorageCard(
              title: 'Disk Usage',
              icon: Icons.storage_outlined,
              used: info.piUsedBytes,
              total: info.piTotalBytes,
              free: info.piFreeBytes,
              fraction: info.piUsedFraction,
            ),
            const SizedBox(height: 16),
            _SectionLabel('Music Library'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoRow(
                        Icons.library_music_outlined,
                        'Tracks',
                        '${info.trackCount}'),
                    const SizedBox(height: 8),
                    _InfoRow(
                        Icons.folder_outlined,
                        'Library size',
                        StorageInfo.formatBytes(info.librarySizeBytes)),
                    if (info.byFormat.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('By format',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: info.byFormat.entries
                            .map((e) => _FormatBadge(e.key, e.value))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('iPod'),
            const SizedBox(height: 8),
            if (!info.ipodConnected)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.usb_off_outlined, color: Colors.grey),
                      SizedBox(width: 12),
                      Text('No iPod connected',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else
              _StorageCard(
                title: 'iPod Storage',
                icon: Icons.devices_outlined,
                used: (info.ipodTotalBytes ?? 0) - (info.ipodFreeBytes ?? 0),
                total: info.ipodTotalBytes ?? 0,
                free: info.ipodFreeBytes ?? 0,
                fraction: info.ipodTotalBytes != null && info.ipodTotalBytes! > 0
                    ? ((info.ipodTotalBytes! - (info.ipodFreeBytes ?? 0)) /
                        info.ipodTotalBytes!)
                    : 0,
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
      );
}

class _StorageCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final int used;
  final int total;
  final int free;
  final double fraction;

  const _StorageCard({
    required this.title,
    required this.icon,
    required this.used,
    required this.total,
    required this.free,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.grey.withAlpha(50),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    fraction > 0.9 ? Colors.red : const Color(0xFFFF9500),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${StorageInfo.formatBytes(used)} used',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  Text(
                    '${StorageInfo.formatBytes(free)} free of ${StorageInfo.formatBytes(total)}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Text(label),
          const Spacer(),
          Text(value, style: const TextStyle(color: Colors.grey)),
        ],
      );
}

class _FormatBadge extends StatelessWidget {
  final String format;
  final int count;
  const _FormatBadge(this.format, this.count);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFF9500).withAlpha(30),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFFF9500).withAlpha(80)),
        ),
        child: Text(
          '${format.toUpperCase()} · $count',
          style: const TextStyle(fontSize: 11, color: Color(0xFFFF9500)),
        ),
      );
}
