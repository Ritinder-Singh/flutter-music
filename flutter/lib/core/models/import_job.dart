enum DownloadItemStatus {
  pending,
  downloading,
  verifying,
  confirmed,
  needsReview,
  failed,
  cancelled,
  skipped;

  static DownloadItemStatus fromString(String s) => switch (s) {
        'pending' => pending,
        'downloading' => downloading,
        'verifying' => verifying,
        'confirmed' => confirmed,
        'needs_review' => needsReview,
        'failed' => failed,
        'cancelled' => cancelled,
        'skipped' => skipped,
        _ => failed,
      };
}

enum QueueStatus {
  pending,
  running,
  completed,
  failed,
  cancelled;

  static QueueStatus fromString(String s) => switch (s) {
        'pending' => pending,
        'running' => running,
        'completed' => completed,
        'failed' => failed,
        'cancelled' => cancelled,
        _ => pending,
      };
}

class DownloadItem {
  final String id;
  final String jobId;
  final String title;
  final String artist;
  final String? isrc;
  final String? sourceUrl;
  final String service;
  final DownloadItemStatus status;
  final double? confidenceScore;
  final String? error;
  final String? trackId;

  const DownloadItem({
    required this.id,
    required this.jobId,
    required this.title,
    required this.artist,
    required this.service,
    required this.status,
    this.isrc,
    this.sourceUrl,
    this.confidenceScore,
    this.error,
    this.trackId,
  });

  factory DownloadItem.fromJson(Map<String, dynamic> j) => DownloadItem(
        id: j['id'] as String,
        jobId: j['job_id'] as String,
        title: j['title'] as String,
        artist: j['artist'] as String,
        service: j['service'] as String,
        status: DownloadItemStatus.fromString(j['status'] as String? ?? 'pending'),
        isrc: j['isrc'] as String?,
        sourceUrl: j['source_url'] as String?,
        confidenceScore: (j['confidence_score'] as num?)?.toDouble(),
        error: j['error'] as String?,
        trackId: j['track_id'] as String?,
      );
}

class ImportJob {
  final String id;
  final String sourceUrl;
  final String service;
  final String playlistName;
  final QueueStatus status;
  final List<DownloadItem> items;
  final int totalTracks;

  const ImportJob({
    required this.id,
    required this.sourceUrl,
    required this.service,
    required this.playlistName,
    required this.status,
    required this.items,
    required this.totalTracks,
  });

  factory ImportJob.fromJson(Map<String, dynamic> j) => ImportJob(
        id: j['id'] as String,
        sourceUrl: j['source_url'] as String,
        service: j['service'] as String,
        playlistName: j['playlist_name'] as String,
        status: QueueStatus.fromString(j['status'] as String? ?? 'pending'),
        items: (j['items'] as List? ?? [])
            .map((i) => DownloadItem.fromJson(i as Map<String, dynamic>))
            .toList(),
        totalTracks: j['total_tracks'] as int? ?? 0,
      );

  int get confirmed => items.where((i) => i.status == DownloadItemStatus.confirmed).length;
  int get needsReview => items.where((i) => i.status == DownloadItemStatus.needsReview).length;
  int get failed => items.where((i) => i.status == DownloadItemStatus.failed).length;
  int get pending =>
      items.where((i) => i.status == DownloadItemStatus.pending || i.status == DownloadItemStatus.downloading || i.status == DownloadItemStatus.verifying).length;
}

class ImportQueueResponse {
  final List<ImportJob> jobs;

  const ImportQueueResponse({required this.jobs});

  factory ImportQueueResponse.fromJson(Map<String, dynamic> j) => ImportQueueResponse(
        jobs: (j['jobs'] as List? ?? [])
            .map((job) => ImportJob.fromJson(job as Map<String, dynamic>))
            .toList(),
      );
}
