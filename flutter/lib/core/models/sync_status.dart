class SyncStatus {
  final String status; // idle | running | completed | cancelled | error
  final bool simulationMode;
  final bool ipodConnected;
  final String? ipodMount;
  final int ipodFreeBytes;
  final int ipodTotalBytes;
  final int total;
  final int processed;
  final double progressPct;
  final String currentTrack;
  final int added;
  final int skipped;
  final int removed;
  final List<String> errors;

  const SyncStatus({
    this.status = 'idle',
    this.simulationMode = false,
    this.ipodConnected = false,
    this.ipodMount,
    this.ipodFreeBytes = 0,
    this.ipodTotalBytes = 0,
    this.total = 0,
    this.processed = 0,
    this.progressPct = 0,
    this.currentTrack = '',
    this.added = 0,
    this.skipped = 0,
    this.removed = 0,
    this.errors = const [],
  });

  factory SyncStatus.fromJson(Map<String, dynamic> j) => SyncStatus(
        status: j['status'] as String? ?? 'idle',
        simulationMode: j['simulation_mode'] as bool? ?? false,
        ipodConnected: j['ipod_connected'] as bool? ?? false,
        ipodMount: j['ipod_mount'] as String?,
        ipodFreeBytes: j['ipod_free_bytes'] as int? ?? 0,
        ipodTotalBytes: j['ipod_total_bytes'] as int? ?? 0,
        total: j['total'] as int? ?? 0,
        processed: j['processed'] as int? ?? 0,
        progressPct: (j['progress_pct'] as num?)?.toDouble() ?? 0,
        currentTrack: j['current_track'] as String? ?? '',
        added: j['added'] as int? ?? 0,
        skipped: j['skipped'] as int? ?? 0,
        removed: j['removed'] as int? ?? 0,
        errors: List<String>.from(j['errors'] as List? ?? []),
      );

  bool get isRunning => status == 'running';
  bool get isDone => status == 'completed' || status == 'cancelled' || status == 'error';

  String get ipodFreeFormatted => _formatBytes(ipodFreeBytes);
  String get ipodTotalFormatted => _formatBytes(ipodTotalBytes);

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
