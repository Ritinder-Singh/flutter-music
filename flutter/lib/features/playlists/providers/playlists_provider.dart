import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/playlist.dart';
import '../../../core/providers/api_client_provider.dart';

final playlistsProvider =
    AsyncNotifierProvider<PlaylistsNotifier, List<Playlist>>(PlaylistsNotifier.new);

class PlaylistsNotifier extends AsyncNotifier<List<Playlist>> {
  @override
  Future<List<Playlist>> build() async {
    final client = ref.watch(apiClientProvider);
    return client.getPlaylists();
  }

  Future<void> create(String name) async {
    final client = ref.read(apiClientProvider);
    final playlist = await client.createPlaylist(name);
    state = AsyncData([...state.valueOrNull ?? [], playlist]);
  }

  Future<void> delete(String id) async {
    final client = ref.read(apiClientProvider);
    await client.deletePlaylist(id);
    state = AsyncData(
      (state.valueOrNull ?? []).where((p) => p.id != id).toList(),
    );
  }

  Future<void> addTrack(String playlistId, String trackId) async {
    final client = ref.read(apiClientProvider);
    final playlists = state.valueOrNull ?? [];
    final target = playlists.firstWhere((p) => p.id == playlistId);
    final updated = await client.updatePlaylist(
      playlistId,
      trackIds: [...target.trackIds, trackId],
    );
    state = AsyncData(
      playlists.map((p) => p.id == playlistId ? updated : p).toList(),
    );
  }

  Future<void> removeTrack(String playlistId, String trackId) async {
    final client = ref.read(apiClientProvider);
    final playlists = state.valueOrNull ?? [];
    final target = playlists.firstWhere((p) => p.id == playlistId);
    final updated = await client.updatePlaylist(
      playlistId,
      trackIds: target.trackIds.where((id) => id != trackId).toList(),
    );
    state = AsyncData(
      playlists.map((p) => p.id == playlistId ? updated : p).toList(),
    );
  }
}
