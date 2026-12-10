import '../source/track.dart';

enum PlayRepeat { off, one, all }

class QueueState {
  const QueueState({
    this.queue = const [],
    this.index = -1,
    this.playing = false,
    this.loading = false,
    this.shuffle = false,
    this.repeat = PlayRepeat.off,
    this.autoplay = true,
    this.error,
    this.errorDetail,
  });

  final List<Track> queue;
  final int index;
  final bool playing;
  final bool loading;
  final bool shuffle;
  final PlayRepeat repeat;

  /// When the queue runs out, keep going with similar songs.
  final bool autoplay;
  final String? error;

  /// Short technical cause of [error], shown small for remote debugging.
  final String? errorDetail;

  Track? get current => index >= 0 && index < queue.length ? queue[index] : null;
}
