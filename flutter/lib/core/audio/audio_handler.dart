import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Bridges just_audio with audio_service so the OS (lock screen, notification
/// shade, headphone buttons) can control playback.
///
/// Skip callbacks are set by PlayerNotifier after the handler is created so
/// queue management stays in a single place.
class PixelPodAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player = AudioPlayer();

  /// Called by PlayerNotifier when a skip-next media button is pressed.
  void Function()? onSkipToNext;

  /// Called by PlayerNotifier when a skip-previous media button is pressed.
  void Function()? onSkipToPrevious;

  PixelPodAudioHandler() {
    // Forward just_audio events to the audio_service playbackState stream
    player.playbackEventStream.map(_stateFromEvent).pipe(playbackState);
  }

  // ── MediaItem update ─────────────────────────────────────────────────────

  void setMediaItem({
    required String id,
    required String title,
    required String artist,
    required String album,
    required Uri artUri,
    Duration? duration,
  }) {
    mediaItem.add(MediaItem(
      id: id,
      title: title,
      artist: artist,
      album: album,
      artUri: artUri,
      duration: duration,
    ));
  }

  // ── BaseAudioHandler overrides ───────────────────────────────────────────

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    await player.stop();
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.idle,
    ));
  }

  @override
  Future<void> skipToNext() async => onSkipToNext?.call();

  @override
  Future<void> skipToPrevious() async => onSkipToPrevious?.call();

  // ── Event transform ──────────────────────────────────────────────────────

  PlaybackState _stateFromEvent(PlaybackEvent event) {
    final playing = player.playing;
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.skipToNext,
        MediaAction.skipToPrevious,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
    );
  }
}
