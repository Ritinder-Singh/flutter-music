import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/track.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../library/widgets/track_tile.dart';
import '../../player/providers/player_provider.dart';
import '../providers/playlists_provider.dart';

class PlaylistDetailScreen extends ConsumerWidget {
  final String playlistId;
  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider).valueOrNull ?? [];
    final library = ref.watch(libraryProvider).valueOrNull ?? [];
    final playlist = playlists.where((p) => p.id == playlistId).firstOrNull;

    if (playlist == null) {
      return const Scaffold(body: Center(child: Text('Playlist not found')));
    }

    final tracks = playlist.trackIds
        .map((id) => library.where((t) => t.id == id).firstOrNull)
        .whereType<Track>()
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(playlist.name),
        actions: [
          if (tracks.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.shuffle),
              tooltip: 'Shuffle play',
              onPressed: () {
                final shuffled = List<Track>.from(tracks)..shuffle();
                ref.read(playerProvider.notifier).playQueue(shuffled, 0);
              },
            ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add tracks',
            onPressed: () => _showAddTracksDialog(context, ref, library, playlist.trackIds),
          ),
        ],
      ),
      body: tracks.isEmpty
          ? const Center(
              child: Text('No tracks in this playlist', style: TextStyle(color: Colors.grey)),
            )
          : ReorderableListView.builder(
              itemCount: tracks.length,
              onReorder: (oldIndex, newIndex) async {
                if (newIndex > oldIndex) newIndex--;
                final reordered = List<String>.from(playlist.trackIds);
                final item = reordered.removeAt(oldIndex);
                reordered.insert(newIndex, item);
                await ref.read(apiClientProvider).updatePlaylist(
                  playlistId,
                  trackIds: reordered,
                );
                ref.invalidate(playlistsProvider);
              },
              itemBuilder: (_, i) => Dismissible(
                key: ValueKey(tracks[i].id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Colors.red,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                onDismissed: (_) => ref
                    .read(playlistsProvider.notifier)
                    .removeTrack(playlistId, tracks[i].id),
                child: TrackTile(
                  track: tracks[i],
                  queue: tracks,
                  queueIndex: i,
                ),
              ),
            ),
    );
  }

  Future<void> _showAddTracksDialog(
    BuildContext context,
    WidgetRef ref,
    List<Track> library,
    List<String> existingIds,
  ) async {
    final available = library.where((t) => !existingIds.contains(t.id)).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All library tracks are already in this playlist')),
      );
      return;
    }

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        expand: false,
        builder: (_, scrollController) => ListView.builder(
          controller: scrollController,
          itemCount: available.length,
          itemBuilder: (_, i) {
            final t = available[i];
            return ListTile(
              title: Text(t.title),
              subtitle: Text(t.artist),
              onTap: () => Navigator.of(ctx).pop(t.id),
            );
          },
        ),
      ),
    );
    if (selected != null) {
      await ref.read(playlistsProvider.notifier).addTrack(playlistId, selected);
    }
  }
}
