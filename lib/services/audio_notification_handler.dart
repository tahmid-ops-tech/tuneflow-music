import 'package:audio_service/audio_service.dart';
import '../models/track.dart';

/// Bridges Android lock-screen & notification media controls with PlayerProvider.
class AudioNotificationHandler extends BaseAudioHandler with SeekHandler {
  Future<void> Function()? onPlayCallback;
  Future<void> Function()? onPauseCallback;
  Future<void> Function()? onNextCallback;
  Future<void> Function()? onPreviousCallback;
  Future<void> Function(Duration position)? onSeekCallback;
  Future<void> Function()? onStopCallback;

  void updateTrack(Track track) {
    mediaItem.add(MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album ?? 'TuneFlow',
      duration: track.duration > Duration.zero ? track.duration : null,
      artUri: Uri.tryParse(track.highResThumbnail),
    ));
  }

  void updatePlayback({
    required bool playing,
    required Duration position,
    required bool buffering,
    required double speed,
  }) {
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.playPause,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: buffering
          ? AudioProcessingState.buffering
          : AudioProcessingState.ready,
      playing: playing,
      updatePosition: position,
      speed: speed,
    ));
  }

  @override
  Future<void> play() async {
    await onPlayCallback?.call();
  }

  @override
  Future<void> pause() async {
    await onPauseCallback?.call();
  }

  @override
  Future<void> skipToNext() async {
    await onNextCallback?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onPreviousCallback?.call();
  }

  @override
  Future<void> seek(Duration position) async {
    await onSeekCallback?.call(position);
  }

  @override
  Future<void> stop() async {
    await onStopCallback?.call();
    playbackState.add(playbackState.value.copyWith(
      playing: false,
      processingState: AudioProcessingState.idle,
    ));
    await super.stop();
  }
}
