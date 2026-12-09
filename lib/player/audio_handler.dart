import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../source/track.dart';
import 'player_controller.dart';
import 'queue_state.dart';

MediaItem mediaItemOf(Track t) => MediaItem(
      id: t.key,
      title: t.title,
      artist: t.artist,
      duration: t.duration,
      artUri: t.thumbUrl.isEmpty ? null : Uri.parse(t.thumbUrl),
    );

/// Bridges lock screen / Control Center / headset buttons to the
/// [PlayerController] and publishes now-playing info.
class MusiqiAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  MusiqiAudioHandler(this.controller, this.player) {
    controller.state.listen(_publish);
    player.playbackEventStream.listen((_) => _publish(controller.value));
  }

  final PlayerController controller;
  final AudioPlayer player;

  void _publish(QueueState s) {
    final cur = s.current;
    if (cur != null && mediaItem.value?.id != cur.key) {
      mediaItem.add(mediaItemOf(cur));
    }
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        s.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      processingState: s.loading
          ? AudioProcessingState.loading
          : cur == null
              ? AudioProcessingState.idle
              : AudioProcessingState.ready,
      playing: s.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      queueIndex: s.index < 0 ? null : s.index,
    ));
  }

  @override
  Future<void> play() => controller.play();

  @override
  Future<void> pause() => controller.pause();

  @override
  Future<void> skipToNext() => controller.next();

  @override
  Future<void> skipToPrevious() => controller.previous();

  @override
  Future<void> seek(Duration position) => controller.seek(position);

  @override
  Future<void> stop() => controller.pause();
}
