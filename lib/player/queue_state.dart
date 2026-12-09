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
    this.error,
  });

  final List<Track> queue;
  final int index;
  final bool playing;
  final bool loading;
  final bool shuffle;
  final PlayRepeat repeat;
  final String? error;

  Track? get current => index >= 0 && index < queue.length ? queue[index] : null;
}
