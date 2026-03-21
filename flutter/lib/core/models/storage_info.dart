class StorageInfo {
  final int piTotalBytes;
  final int piUsedBytes;
  final int piFreeBytes;
  final int librarySizeBytes;
  final int trackCount;
  final Map<String, int> byFormat;
  final bool ipodConnected;
  final int? ipodTotalBytes;
  final int? ipodFreeBytes;

  const StorageInfo({
    required this.piTotalBytes,
    required this.piUsedBytes,
    required this.piFreeBytes,
    required this.librarySizeBytes,
    required this.trackCount,
    required this.byFormat,
    required this.ipodConnected,
    this.ipodTotalBytes,
    this.ipodFreeBytes,
  });

  factory StorageInfo.fromJson(Map<String, dynamic> j) => StorageInfo(
        piTotalBytes: j['pi_total_bytes'] as int? ?? 0,
        piUsedBytes: j['pi_used_bytes'] as int? ?? 0,
        piFreeBytes: j['pi_free_bytes'] as int? ?? 0,
        librarySizeBytes: j['library_size_bytes'] as int? ?? 0,
        trackCount: j['track_count'] as int? ?? 0,
        byFormat: Map<String, int>.from(
          (j['by_format'] as Map? ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
        ),
        ipodConnected: j['ipod_connected'] as bool? ?? false,
        ipodTotalBytes: j['ipod_total_bytes'] as int?,
        ipodFreeBytes: j['ipod_free_bytes'] as int?,
      );

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  double get piUsedFraction => piTotalBytes > 0 ? piUsedBytes / piTotalBytes : 0;
}
