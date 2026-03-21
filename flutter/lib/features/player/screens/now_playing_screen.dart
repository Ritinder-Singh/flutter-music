import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../../shared/widgets/animated_waveform.dart';
import '../../../shared/widgets/track_art.dart';
import '../providers/player_provider.dart';

class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerProvider);

    if (!state.hasTrack) {
      return const Scaffold(body: Center(child: Text('Nothing playing')));
    }

    final track = state.currentTrack!;
    final artUrl = ref.read(apiClientProvider).trackArtUrl(track.id);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          children: [
            const Text('Now Playing', style: TextStyle(fontSize: 12, color: Colors.grey)),
            if (track.album.isNotEmpty && track.album != 'Unknown Album')
              Text(track.album, style: const TextStyle(fontSize: 13)),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const SizedBox(height: 24),
              // Album art
              Expanded(
                flex: 5,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: TrackArt(
                      artUrl: artUrl,
                      trackId: track.id,
                      title: track.title,
                      size: double.infinity,
                      borderRadius: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Waveform visualiser
              AnimatedWaveform(isPlaying: state.isPlaying),
              const SizedBox(height: 20),
              // Track info
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.artist,
                          style: const TextStyle(color: Colors.grey, fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Seek bar
              _SeekBar(state: state, ref: ref),
              const SizedBox(height: 24),
              // Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    iconSize: 36,
                    icon: const Icon(Icons.skip_previous_rounded),
                    color: state.hasPrevious ? Colors.white : Colors.grey,
                    onPressed: state.hasPrevious
                        ? () => ref.read(playerProvider.notifier).previous()
                        : null,
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF9500),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      iconSize: 40,
                      icon: Icon(
                        state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                      color: Colors.black,
                      onPressed: () => ref.read(playerProvider.notifier).togglePlayPause(),
                    ),
                  ),
                  IconButton(
                    iconSize: 36,
                    icon: const Icon(Icons.skip_next_rounded),
                    color: state.hasNext ? Colors.white : Colors.grey,
                    onPressed: state.hasNext
                        ? () => ref.read(playerProvider.notifier).next()
                        : null,
                  ),
                ],
              ),
              const Spacer(flex: 1),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeekBar extends StatelessWidget {
  final PlayerState state;
  final WidgetRef ref;

  const _SeekBar({required this.state, required this.ref});

  @override
  Widget build(BuildContext context) {
    final total = state.duration.inSeconds.toDouble();
    final current = state.position.inSeconds.toDouble().clamp(0.0, total > 0 ? total : 1.0);

    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: const Color(0xFFFF9500),
            inactiveTrackColor: Colors.grey[800],
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: current,
            min: 0,
            max: total > 0 ? total : 1.0,
            onChanged: (v) => ref
                .read(playerProvider.notifier)
                .seek(Duration(seconds: v.toInt())),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_fmt(state.position), style: const TextStyle(color: Colors.grey, fontSize: 12)),
              Text(_fmt(state.duration), style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
