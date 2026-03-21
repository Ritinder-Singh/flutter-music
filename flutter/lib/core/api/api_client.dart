import 'package:dio/dio.dart';
import 'auth_interceptor.dart';
import '../models/auth_status.dart';
import '../models/import_job.dart';
import '../models/linked_playlist.dart';
import '../models/playlist.dart';
import '../models/storage_info.dart';
import '../models/sync_status.dart';
import '../models/track.dart';
import '../models/track_update.dart';

class ApiClient {
  final Dio _dio;
  final String baseUrl;

  ApiClient(
    this.baseUrl, {
    String? Function()? getToken,
    void Function()? onUnauthorized,
  }) : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
        )) {
    _dio.interceptors.add(AuthInterceptor(
      getToken: getToken ?? () => null,
      onUnauthorized: onUnauthorized ?? () {},
    ));
  }

  // ── Library ─────────────────────────────────────────────────────────────

  Future<List<Track>> getTracks({
    String sort = 'title',
    int limit = 200,
    int offset = 0,
  }) async {
    final res = await _dio.get<List>('/library', queryParameters: {
      'sort': sort,
      'limit': limit,
      'offset': offset,
    });
    return res.data!.map((j) => Track.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<List<Track>> searchTracks(String q) async {
    final res = await _dio.get<List>('/library/search', queryParameters: {'q': q});
    return res.data!.map((j) => Track.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<void> refreshLibrary() => _dio.post('/library/refresh');

  Future<void> startRetag() => _dio.post('/library/retag');

  Future<Map<String, dynamic>> getRetagStatus() async {
    final res = await _dio.get<Map<String, dynamic>>('/library/retag/status');
    return res.data!;
  }

  Future<Track> uploadTrack(String filePath, String filename) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: filename),
    });
    final res = await _dio.post<Map<String, dynamic>>(
      '/library/upload',
      data: formData,
      options: Options(
        receiveTimeout: const Duration(minutes: 5),
        sendTimeout: const Duration(minutes: 5),
      ),
    );
    return Track.fromJson(res.data!);
  }

  Future<void> deleteTrack(String id) => _dio.delete('/library/track/$id');

  Future<Track> updateTrack(String id, TrackUpdate update) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/library/track/$id',
      data: update.toJson(),
    );
    return Track.fromJson(res.data!);
  }

  // ── Playlists ────────────────────────────────────────────────────────────

  Future<List<Playlist>> getPlaylists() async {
    final res = await _dio.get<List>('/playlists');
    return res.data!.map((j) => Playlist.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<Playlist> createPlaylist(String name, {List<String> trackIds = const []}) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/playlists',
      data: {'name': name, 'track_ids': trackIds},
    );
    return Playlist.fromJson(res.data!);
  }

  Future<Playlist> updatePlaylist(
    String id, {
    String? name,
    List<String>? trackIds,
  }) async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/playlists/$id',
      data: {
        if (name != null) 'name': name,
        if (trackIds != null) 'track_ids': trackIds,
      },
    );
    return Playlist.fromJson(res.data!);
  }

  Future<void> deletePlaylist(String id) => _dio.delete('/playlists/$id');

  // ── Sync ─────────────────────────────────────────────────────────────────

  Future<SyncStatus> getSyncStatus() async {
    final res = await _dio.get<Map<String, dynamic>>('/sync/status');
    return SyncStatus.fromJson(res.data!);
  }

  Future<void> startSync({List<String>? playlistIds, bool dryRun = false}) async {
    await _dio.post('/sync/start', data: {
      'playlist_ids': playlistIds,
      'dry_run': dryRun,
    });
  }

  Future<void> cancelSync() => _dio.post('/sync/cancel');

  // ── Import ───────────────────────────────────────────────────────────────

  Future<ImportJob> importPlaylist(String url) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/import/playlist',
      data: {'url': url},
    );
    return ImportJob.fromJson(res.data!);
  }

  Future<ImportQueueResponse> getImportQueue() async {
    final res = await _dio.get<Map<String, dynamic>>('/import/queue');
    return ImportQueueResponse.fromJson(res.data!);
  }

  Future<void> cancelImport(String jobId) => _dio.post('/import/cancel/$jobId');

  Future<void> retryDownload(String jobId, String itemId) =>
      _dio.post('/import/retry/$jobId/$itemId');

  Future<void> reviewDownload(String jobId, String itemId, {required bool accept}) =>
      _dio.post('/import/review/$jobId/$itemId', data: {'accept': accept});

  Future<List<LinkedPlaylist>> getLinkedPlaylists() async {
    final res = await _dio.get<Map<String, dynamic>>('/import/linked');
    final list = res.data!['linked_playlists'] as List;
    return list
        .map((j) => LinkedPlaylist.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<LinkedPlaylist> createLinkedPlaylist({
    required String sourceUrl,
    required String service,
    required String pixelpodPlaylistId,
    required String playlistName,
    String schedule = 'nightly',
  }) async {
    final res = await _dio.post<Map<String, dynamic>>('/import/linked', data: {
      'source_url': sourceUrl,
      'service': service,
      'pixelpod_playlist_id': pixelpodPlaylistId,
      'playlist_name': playlistName,
      'schedule': schedule,
    });
    return LinkedPlaylist.fromJson(res.data!);
  }

  Future<void> deleteLinkedPlaylist(String id) => _dio.delete('/import/linked/$id');

  // ── Auth ─────────────────────────────────────────────────────────────────

  Future<String> login(String username, String password) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'username': username, 'password': password},
    );
    return res.data!['access_token'] as String;
  }

  Future<String> getSpotifyAuthUrl() async {
    final res = await _dio.get<Map<String, dynamic>>('/auth/spotify/authorize');
    return res.data!['auth_url'] as String;
  }

  Future<AuthStatus> getAuthStatus() async {
    final res = await _dio.get<Map<String, dynamic>>('/auth/status');
    return AuthStatus.fromJson(res.data!);
  }

  // ── System ───────────────────────────────────────────────────────────────

  Future<StorageInfo> getStorage() async {
    final res = await _dio.get<Map<String, dynamic>>('/system/storage');
    return StorageInfo.fromJson(res.data!);
  }

  // ── URL helpers (used by audio player and image widgets) ─────────────────

  String trackStreamUrl(String trackId) => '$baseUrl/library/track/$trackId/stream';
  String trackArtUrl(String trackId) => '$baseUrl/library/track/$trackId/art';
}
