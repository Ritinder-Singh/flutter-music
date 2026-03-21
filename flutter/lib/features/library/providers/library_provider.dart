import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/track.dart';
import '../../../core/models/track_update.dart';
import '../../../core/providers/api_client_provider.dart';

final libraryProvider = AsyncNotifierProvider<LibraryNotifier, List<Track>>(LibraryNotifier.new);

class LibraryNotifier extends AsyncNotifier<List<Track>> {
  @override
  Future<List<Track>> build() async {
    final client = ref.watch(apiClientProvider);
    return client.getTracks();
  }

  Future<void> refresh() async {
    final client = ref.read(apiClientProvider);
    await client.refreshLibrary();
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => client.getTracks());
  }

  Future<void> deleteTrack(String trackId) async {
    await ref.read(apiClientProvider).deleteTrack(trackId);
    final current = state.value ?? [];
    state = AsyncData(current.where((t) => t.id != trackId).toList());
  }

  Future<Track> updateTrack(String trackId, TrackUpdate update) async {
    final updated = await ref.read(apiClientProvider).updateTrack(trackId, update);
    final current = state.value ?? [];
    state = AsyncData(current.map((t) => t.id == trackId ? updated : t).toList());
    return updated;
  }
}
