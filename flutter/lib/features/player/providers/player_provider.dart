import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../../core/audio/audio_handler.dart';
import '../../../core/models/track.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../../core/providers/audio_handler_provider.dart';

class PlayerState {
  final Track? currentTrack;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final List<Track> queue;
  final int queueIndex;

  const PlayerState({
    this.currentTrack,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.queue = const [],
    this.queueIndex = 0,
  });

  bool get hasTrack => currentTrack != null;

  bool get hasPrevious => queueIndex > 0;
  bool get hasNext => queueIndex < queue.length - 1;

  PlayerState copyWith({
    Track? currentTrack,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    List<Track>? queue,
    int? queueIndex,
  }) =>
      PlayerState(
        currentTrack: currentTrack ?? this.currentTrack,
        isPlaying: isPlaying ?? this.isPlaying,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        queue: queue ?? this.queue,
        queueIndex: queueIndex ?? this.queueIndex,
      );
}

final playerProvider = NotifierProvider<PlayerNotifier, PlayerState>(PlayerNotifier.new);

class PlayerNotifier extends Notifier<PlayerState> {
  late final PixelPodAudioHandler _handler;

  @override
  PlayerState build() {
    _handler = ref.read(audioHandlerProvider);

    // Wire OS media button callbacks back into queue logic
    _handler.onSkipToNext = () {
      if (state.hasNext) _playAtIndex(state.queueIndex + 1);
    };
    _handler.onSkipToPrevious = () {
      if (state.position.inSeconds > 3) {
        _handler.seek(Duration.zero);
      } else if (state.hasPrevious) {
        _playAtIndex(state.queueIndex - 1);
      }
    };

    _handler.player.positionStream.listen((pos) {
      state = state.copyWith(position: pos);
    });

    _handler.player.durationStream.listen((dur) {
      if (dur != null) state = state.copyWith(duration: dur);
    });

    _handler.player.playingStream.listen((playing) {
      state = state.copyWith(isPlaying: playing);
    });

    // Auto-advance queue on track completion
    _handler.player.processingStateStream.listen((ps) {
      if (ps == ProcessingState.completed && state.hasNext) {
        _playAtIndex(state.queueIndex + 1);
      }
    });

    return const PlayerState();
  }

  Future<void> playTrack(Track track) async {
    state = state.copyWith(
      currentTrack: track,
      queue: [track],
      queueIndex: 0,
      position: Duration.zero,
    );
    await _loadAndPlay(track);
  }

  Future<void> playQueue(List<Track> tracks, int startIndex) async {
    state = state.copyWith(
      queue: tracks,
      queueIndex: startIndex,
      currentTrack: tracks[startIndex],
      position: Duration.zero,
    );
    await _playAtIndex(startIndex);
  }

  Future<void> _playAtIndex(int index) async {
    final track = state.queue[index];
    state = state.copyWith(
      currentTrack: track,
      queueIndex: index,
      position: Duration.zero,
    );
    await _loadAndPlay(track);
  }

  Future<void> _loadAndPlay(Track track) async {
    final apiClient = ref.read(apiClientProvider);
    _handler.setMediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      artUri: Uri.parse(apiClient.trackArtUrl(track.id)),
    );
    await _handler.player.setUrl(
      apiClient.trackStreamUrl(track.id),
      headers: {'Accept': '*/*'},
    );
    await _handler.play();
  }

  Future<void> togglePlayPause() async {
    if (_handler.player.playing) {
      await _handler.pause();
    } else {
      await _handler.play();
    }
  }

  Future<void> seek(Duration position) async => _handler.seek(position);

  Future<void> next() async {
    if (state.hasNext) await _playAtIndex(state.queueIndex + 1);
  }

  Future<void> previous() async {
    if (state.position.inSeconds > 3) {
      await _handler.seek(Duration.zero);
    } else if (state.hasPrevious) {
      await _playAtIndex(state.queueIndex - 1);
    }
  }

  Future<void> stop() async {
    await _handler.stop();
    state = const PlayerState();
  }
}
