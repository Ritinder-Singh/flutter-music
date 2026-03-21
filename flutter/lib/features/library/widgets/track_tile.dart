import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/track.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../../shared/widgets/track_art.dart';
import '../../player/providers/player_provider.dart';

class TrackTile extends ConsumerWidget {
  final Track track;
  final List<Track>? queue;
  final int? queueIndex;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const TrackTile({
    super.key,
    required this.track,
    this.queue,
    this.queueIndex,
    this.onTap,
    this.onLongPress,
  });

  static String _subtitle(String artist, String album) {
    final a = artist == 'Unknown Artist' ? '' : artist;
    final b = album == 'Unknown Album' ? '' : album;
    if (a.isNotEmpty && b.isNotEmpty) return '$a · $b';
    if (a.isNotEmpty) return a;
    if (b.isNotEmpty) return b;
    return '';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artUrl = ref.read(apiClientProvider).trackArtUrl(track.id);
    final playerState = ref.watch(playerProvider);
    final isCurrentTrack = playerState.currentTrack?.id == track.id;

    return ListTile(
      leading: TrackArt(
        artUrl: artUrl,
        trackId: track.id,
        title: track.title,
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: isCurrentTrack ? FontWeight.w700 : FontWeight.normal,
          color: isCurrentTrack ? const Color(0xFFFF9500) : null,
        ),
      ),
      subtitle: Text(
        _subtitle(track.artist, track.album),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Text(
        track.durationFormatted,
        style: const TextStyle(color: Colors.grey, fontSize: 13),
      ),
      onTap: onTap ??
          () {
            if (queue != null && queueIndex != null) {
              ref.read(playerProvider.notifier).playQueue(queue!, queueIndex!);
            } else {
              ref.read(playerProvider.notifier).playTrack(track);
            }
          },
      onLongPress: onLongPress,
    );
  }
}
