class LinkedPlaylist {
  final String id;
  final String sourceUrl;
  final String service;
  final String pixelpodPlaylistId;
  final String playlistName;
  final String schedule;
  final String? lastSyncedAt;

  const LinkedPlaylist({
    required this.id,
    required this.sourceUrl,
    required this.service,
    required this.pixelpodPlaylistId,
    required this.playlistName,
    required this.schedule,
    this.lastSyncedAt,
  });

  factory LinkedPlaylist.fromJson(Map<String, dynamic> j) => LinkedPlaylist(
        id: j['id'] as String,
        sourceUrl: j['source_url'] as String,
        service: j['service'] as String,
        pixelpodPlaylistId: j['pixelpod_playlist_id'] as String,
        playlistName: j['playlist_name'] as String,
        schedule: j['schedule'] as String? ?? 'nightly',
        lastSyncedAt: j['last_synced_at'] as String?,
      );
}
