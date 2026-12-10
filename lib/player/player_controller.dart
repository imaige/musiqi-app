import 'dart:async';
import 'dart:math';

import '../l10n/strings.dart';
import '../source/music_source.dart';
import '../source/stream_cache.dart';
import '../source/track.dart';
import 'audio_backend.dart';
import 'queue_state.dart';

/// Queue + playback logic. Loads one track at a time and resolves the
/// stream URL just before playing (URLs expire).
class PlayerController {
  PlayerController({
    required this.backend,
    required this.source,
    required this.cache,
    this.localPathFor,
    DateTime Function()? now,
    this.onTrackStarted,
    Future<void> Function(Duration)? delay,
    this.resolveTimeout = const Duration(seconds: 20),
    this.playableUrl,
    this.playableFile,
  })  : _now = now ?? DateTime.now,
        _delay = delay ?? Future<void>.delayed {
    _subs.add(backend.completed.listen((_) => _onCompleted()));
    _subs.add(backend.errors.listen((e) => _fail(S.streamError, e)));
  }

  final AudioBackend backend;
  final MusicSource source;
  final StreamCache cache;
  final String? Function(Track)? localPathFor;
  final void Function(Track)? onTrackStarted;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final Duration resolveTimeout;

  /// Turns a resolved stream into the URL handed to the audio backend
  /// (iOS: a local HLS playlist, so seeking works). Default: the URL as is.
  final Future<Uri> Function(ResolvedStream)? playableUrl;

  /// Same for downloaded files; null result plays the file directly.
  final Future<Uri?> Function(String path)? playableFile;

  final _subs = <StreamSubscription<Object?>>[];
  final _state = StreamController<QueueState>.broadcast();
  QueueState _s = const QueueState();
  List<Track> _original = const [];
  DateTime? _urlExpiresAt; // null when playing a local file
  bool _resumeAfterInterruption = false;
  int _loadToken = 0;

  Stream<QueueState> get state => _state.stream;
  QueueState get value => _s;
  List<Track> get queue => _s.queue;
  Track? get current => _s.current;

  void _emit(QueueState s) {
    _s = s;
    _state.add(s);
  }

  QueueState _copy({
    List<Track>? queue,
    int? index,
    bool? playing,
    bool? loading,
    bool? shuffle,
    PlayRepeat? repeat,
    bool? autoplay,
    String? error,
    String? errorDetail,
    bool clearError = false,
  }) =>
      QueueState(
        queue: queue ?? _s.queue,
        index: index ?? _s.index,
        playing: playing ?? _s.playing,
        loading: loading ?? _s.loading,
        shuffle: shuffle ?? _s.shuffle,
        repeat: repeat ?? _s.repeat,
        autoplay: autoplay ?? _s.autoplay,
        error: clearError ? null : (error ?? _s.error),
        errorDetail: clearError ? null : (errorDetail ?? _s.errorDetail),
      );

  Future<void> playTracks(List<Track> tracks, {int start = 0}) async {
    if (tracks.isEmpty) return;
    _original = List.unmodifiable(tracks);
    var q = List<Track>.of(tracks);
    var idx = start.clamp(0, tracks.length - 1);
    if (_s.shuffle) {
      q = _shuffled(tracks, tracks[idx]);
      idx = 0;
    }
    _emit(_copy(queue: q, index: idx));
    await _loadAndPlay();
  }

  void enqueue(Track t) {
    _original = [..._original, t];
    _emit(_copy(queue: [..._s.queue, t], index: _s.index < 0 ? 0 : _s.index));
  }

  Future<void> next() async {
    if (_s.queue.isEmpty) return;
    var i = _s.index + 1;
    if (i >= _s.queue.length) {
      if (_s.repeat != PlayRepeat.all) return;
      i = 0;
    }
    _emit(_copy(index: i));
    await _loadAndPlay();
  }

  Future<void> previous() async {
    if (_s.queue.isEmpty) return;
    if (backend.position > const Duration(seconds: 3) || _s.index == 0) {
      await backend.seek(Duration.zero);
      return;
    }
    _emit(_copy(index: _s.index - 1));
    await _loadAndPlay();
  }

  Future<void> jumpTo(int index) async {
    if (index < 0 || index >= _s.queue.length) return;
    _emit(_copy(index: index));
    await _loadAndPlay();
  }

  void setShuffle(bool on) {
    final cur = current;
    if (on == _s.shuffle) return;
    if (cur == null) {
      _emit(_copy(shuffle: on));
      return;
    }
    if (on) {
      _emit(_copy(queue: _shuffled(_original, cur), index: 0, shuffle: true));
    } else {
      _emit(_copy(queue: List.of(_original), index: _original.indexOf(cur), shuffle: false));
    }
  }

  void setRepeat(PlayRepeat m) => _emit(_copy(repeat: m));

  void setAutoplay(bool on) => _emit(_copy(autoplay: on));

  Future<void> play() async {
    final cur = current;
    if (cur == null) return;
    final exp = _urlExpiresAt;
    if (exp != null && exp.difference(_now()) < const Duration(minutes: 5)) {
      final at = backend.position;
      cache.remove(cur.key);
      if (!await _setSource(cur)) return;
      await backend.seek(at);
    }
    await backend.play();
    _emit(_copy(playing: true, clearError: true));
  }

  Future<void> pause() async {
    _resumeAfterInterruption = false;
    await backend.pause();
    _emit(_copy(playing: false));
  }

  /// Stops playback if [t] is the current track, so its file can be deleted.
  Future<void> releaseIfCurrent(Track t) async {
    if (current != t) return;
    _loadToken++;
    await backend.stop();
    _emit(_copy(playing: false, loading: false));
  }

  Future<void> togglePlay() => _s.playing ? pause() : play();

  Future<void> seek(Duration d) => backend.seek(d);

  /// Audio session interruptions (phone call, Siri).
  Future<void> onInterruption({required bool begin, bool shouldResume = false}) async {
    if (begin) {
      final wasPlaying = backend.playing;
      await backend.pause();
      _emit(_copy(playing: false));
      _resumeAfterInterruption = wasPlaying;
    } else if (shouldResume && _resumeAfterInterruption) {
      _resumeAfterInterruption = false;
      await play();
    }
  }

  Future<void> _loadAndPlay() async {
    final cur = current;
    if (cur == null) return;
    final token = ++_loadToken;
    _emit(_copy(loading: true, clearError: true));
    // The old song must not keep playing while (or after failing) to load.
    if (backend.playing) await backend.stop();
    if (!await _setSource(cur, token: token)) return;
    if (token != _loadToken) return; // user skipped meanwhile
    onTrackStarted?.call(cur);
    await backend.play();
    _emit(_copy(playing: true, loading: false));
    unawaited(_extendThenPrefetch(cur, token));
  }

  /// When the last queued song starts, append its radio (songs not yet
  /// queued) so playback goes on, then resolve the next streams early.
  Future<void> _extendThenPrefetch(Track cur, int token) async {
    if (_s.autoplay && _s.repeat == PlayRepeat.off && _s.index == _s.queue.length - 1) {
      try {
        final more = await source.related(cur.id).timeout(resolveTimeout);
        if (token != _loadToken) return;
        final have = _s.queue.toSet();
        final add = [
          for (final t in more)
            if (have.add(t)) t
        ];
        if (add.isNotEmpty) {
          _original = [..._original, ...add];
          _emit(_copy(queue: [..._s.queue, ...add]));
        }
      } catch (_) {
        // no radio (offline, YouTube change): the queue just ends
      }
    }
    await _prefetchNext();
  }

  /// How many upcoming tracks get their stream resolved ahead.
  static const prefetchCount = 3;

  /// Resolves upcoming streams early, while the app is likely in the
  /// foreground (iOS may freeze the JS WebView behind the lock screen)
  /// and so the ad wait passes while the current track plays.
  Future<void> _prefetchNext() async {
    final q = _s.queue;
    final cur = current;
    for (var k = 1; k <= prefetchCount && k < q.length; k++) {
      var i = _s.index + k;
      if (i >= q.length) {
        if (_s.repeat != PlayRepeat.all) break;
        i -= q.length;
      }
      final next = q[i];
      if (next == cur) break;
      if (localPathFor?.call(next) != null || cache.get(next.key) != null) continue;
      try {
        cache.put(next.key, await source.resolveStream(next.id).timeout(resolveTimeout));
      } catch (_) {
        // played later through the normal path, which reports errors
      }
    }
  }

  /// Sets local file or resolved URL. Returns false on failure (state updated).
  Future<bool> _setSource(Track t, {int? token}) async {
    final local = localPathFor?.call(t);
    try {
      if (local != null) {
        _urlExpiresAt = null;
        final url = await playableFile?.call(local);
        if (url != null) {
          await backend.setUrl(url);
        } else {
          await backend.setFile(local);
        }
        return true;
      }
      var rs = cache.get(t.key);
      if (rs == null || rs.expiresAt.difference(_now()) < const Duration(minutes: 5)) {
        rs = await source.resolveStream(t.id).timeout(resolveTimeout);
        cache.put(t.key, rs);
      }
      final wait = rs.availableAt?.difference(_now());
      if (wait != null && wait > Duration.zero) await _delay(wait);
      if (token != null && token != _loadToken) return false; // skipped meanwhile
      final url = await (playableUrl?.call(rs) ?? Future.value(rs.url));
      if (token != null && token != _loadToken) return false;
      _urlExpiresAt = rs.expiresAt;
      await backend.setUrl(url);
      return true;
    } on SourceUnavailableException catch (e) {
      _fail(S.sourceUnavailable, e);
      return false;
    } catch (e) {
      _fail(S.streamError, e);
      return false;
    }
  }

  void _fail(String msg, [Object? cause]) {
    var d = cause?.toString() ?? '';
    if (d.length > 160) d = '${d.substring(0, 160)}...';
    _emit(_copy(playing: false, loading: false, error: msg, errorDetail: d));
  }

  Future<void> _onCompleted() async {
    if (_s.repeat == PlayRepeat.one) {
      await backend.seek(Duration.zero);
      await backend.play();
      return;
    }
    if (_s.index + 1 >= _s.queue.length && _s.repeat == PlayRepeat.off) {
      await backend.pause();
      await backend.seek(Duration.zero);
      _emit(_copy(playing: false));
      return;
    }
    await next();
  }

  List<Track> _shuffled(List<Track> all, Track first) {
    final rest = all.where((t) => t != first).toList()..shuffle(Random());
    return [first, ...rest];
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _state.close();
  }
}
