import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/l10n/strings.dart';
import '../helpers/fakes.dart';
import 'package:musiqi_app/player/player_controller.dart';
import 'package:musiqi_app/player/queue_state.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/stream_cache.dart';
import 'package:musiqi_app/source/track.dart';


Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeBackend b;
  late FakeSource src;
  late PlayerController c;
  late QueueState last;
  DateTime clock = DateTime(2026, 1, 1, 12);

  late List<Duration> delays;
  Future<void> Function(Duration)? delayFn;

  PlayerController make({String? Function(Track)? local, Duration? timeout}) {
    final pc = PlayerController(
        backend: b,
        source: src,
        cache: StreamCache(),
        localPathFor: local,
        now: () => clock,
        delay: (d) async {
          delays.add(d);
          await delayFn?.call(d);
        },
        resolveTimeout: timeout ?? const Duration(seconds: 20));
    pc.state.listen((s) => last = s);
    return pc;
  }

  setUp(() {
    delays = [];
    delayFn = null;
    clock = DateTime.now();
    b = FakeBackend();
    src = FakeSource()..now = () => clock;
    c = make();
  });

  test('plays_local_file_when_available', () async {
    c = make(local: (tr) => tr.id == '1' ? 'C:/m/yt_1.m4a' : null);
    await c.playTracks([t('1')]);
    expect(b.log, ['file:C:/m/yt_1.m4a', 'play']);
    expect(src.resolves, 0);
  });

  test('resolves_stream_when_not_local', () async {
    await c.playTracks([t('1'), t('2')], start: 1);
    expect(b.log.first, startsWith('url:https://s/2/'));
    expect(c.current, t('2'));
    await tick();
    expect(last.playing, isTrue);
    expect(last.index, 1);
  });

  test('next_previous_and_repeat_modes', () async {
    await c.playTracks([t('1'), t('2')]);
    await c.next();
    expect(c.current, t('2'));
    // end of queue, repeat off: stops
    b.complete();
    await tick();
    expect(c.current, t('2'));
    expect(b.playing, isFalse);
    // repeat all wraps
    c.setRepeat(PlayRepeat.all);
    await c.next();
    expect(c.current, t('1'));
    // repeat one restarts same track on completion
    c.setRepeat(PlayRepeat.one);
    b.log.clear();
    b.complete();
    await tick();
    expect(c.current, t('1'));
    expect(b.log, containsAllInOrder(['seek:0', 'play']));
    // previous after 3s restarts, before 3s goes back
    c.setRepeat(PlayRepeat.off);
    await c.next(); // now 2
    b.pos = const Duration(seconds: 10);
    await c.previous();
    expect(c.current, t('2'));
    expect(b.pos, Duration.zero);
    await c.previous();
    expect(c.current, t('1'));
  });

  test('shuffle_keeps_current_track', () async {
    final list = [for (var i = 0; i < 20; i++) t('$i')];
    await c.playTracks(list, start: 5);
    c.setShuffle(true);
    expect(c.current, t('5'));
    expect(c.queue.toSet(), list.toSet());
    expect(c.queue.first, t('5'));
    c.setShuffle(false);
    expect(c.current, t('5'));
    expect(c.queue, list);
  });

  test('enqueue_adds_to_end', () async {
    await c.playTracks([t('1')]);
    c.enqueue(t('9'));
    expect(c.queue.last, t('9'));
  });

  test('resumes_after_url_expiry', () async {
    await c.playTracks([t('1')]);
    b.pos = const Duration(seconds: 42);
    await c.pause();
    clock = clock.add(const Duration(hours: 2));
    b.log.clear();
    await c.play();
    expect(src.resolves, 2);
    expect(b.log, ['url:https://s/1/2', 'seek:42', 'play']);
  });

  test('stream_error_pauses_and_reports', () async {
    await c.playTracks([t('1')]);
    b.fail(Exception('network'));
    await tick();
    expect(last.playing, isFalse);
    expect(last.error, S.streamError);
    expect(last.errorDetail, contains('network'));
  });

  test('resolve_failure_reports_error', () async {
    final failing = _FailSource();
    c = PlayerController(backend: b, source: failing, cache: StreamCache());
    c.state.listen((s) => last = s);
    await c.playTracks([t('1')]);
    await tick();
    expect(last.playing, isFalse);
    expect(last.error, S.sourceUnavailable);
    expect(last.errorDetail, contains('SourceUnavailableException'));
  });

  test('interruption_pauses_and_resumes', () async {
    await c.playTracks([t('1')]);
    await c.onInterruption(begin: true);
    expect(b.playing, isFalse);
    await c.onInterruption(begin: false, shouldResume: true);
    expect(b.playing, isTrue);
    // user paused before interruption: do not auto-resume
    await c.pause();
    await c.onInterruption(begin: true);
    await c.onInterruption(begin: false, shouldResume: true);
    expect(b.playing, isFalse);
  });

  test('release_if_current_stops_playback', () async {
    await c.playTracks([t('1'), t('2')]);
    await c.releaseIfCurrent(t('2'));
    expect(b.log.contains('stop'), isFalse);
    await c.releaseIfCurrent(t('1'));
    expect(b.log.last, 'stop');
    await tick();
    expect(last.playing, isFalse);
  });

  test('on_track_started_called', () async {
    final started = <String>[];
    c = PlayerController(
        backend: b, source: src, cache: StreamCache(), onTrackStarted: (tr) => started.add(tr.id));
    await c.playTracks([t('1'), t('2')]);
    await c.next();
    expect(started, ['1', '2']);
  });

  test('waits_for_ad_time_before_setting_url', () async {
    src.wait = const Duration(seconds: 6);
    await c.playTracks([t('1')]);
    expect(delays, [const Duration(seconds: 6)]);
    expect(b.log, ['url:https://s/1/1', 'play']);
  });

  test('no_wait_when_url_ready', () async {
    await c.playTracks([t('1')]);
    expect(delays, isEmpty);
  });

  test('skip_during_wait_drops_stale_track', () async {
    src.wait = const Duration(seconds: 6);
    final hold = Completer<void>();
    delayFn = (_) => hold.future;
    final first = c.playTracks([t('1'), t('2')]);
    await tick();
    delayFn = null;
    final second = c.next();
    await tick();
    hold.complete();
    await first;
    await second;
    expect(b.log.where((e) => e.startsWith('url:')).toList(), ['url:https://s/2/2']);
    expect(c.current, t('2'));
  });

  test('prefetches_next_three_tracks_after_start', () async {
    await c.playTracks([for (var i = 1; i <= 6; i++) t('$i')]);
    await tick();
    expect(src.resolvedIds, ['1', '2', '3', '4']);
    await c.next();
    await tick();
    expect(src.resolvedIds, ['1', '2', '3', '4', '5'], reason: 'track 2 from cache, 5 prefetched');
    expect(b.log.where((e) => e.startsWith('url:')).last, 'url:https://s/2/2');
  });

  test('no_prefetch_for_local_next_track', () async {
    c = make(local: (tr) => tr.id == '2' ? 'C:/m/2.m4a' : null);
    await c.playTracks([t('1'), t('2')]);
    await tick();
    expect(src.resolvedIds, ['1']);
  });

  test('switching_stops_old_track_while_resolving', () async {
    await c.playTracks([t('1'), t('2'), t('3'), t('4'), t('5'), t('6')]);
    await tick();
    expect(b.isPlaying, isTrue);
    src.gate = Completer<void>();
    final f = c.jumpTo(5); // track 6: not prefetched, resolve hangs
    await tick();
    expect(b.isPlaying, isFalse, reason: 'old song must not keep playing');
    src.gate!.complete();
    await f;
    expect(b.isPlaying, isTrue);
  });

  test('maps_resolved_stream_to_playable_url', () async {
    c = PlayerController(
        backend: b,
        source: src,
        cache: StreamCache(),
        playableUrl: (rs) async => Uri.parse('http://127.0.0.1:1/${rs.url.pathSegments.first}.m3u8'));
    await c.playTracks([t('1')]);
    expect(b.log, contains('url:http://127.0.0.1:1/1.m3u8'));
  });

  test('local_file_goes_through_playable_file', () async {
    c = PlayerController(
        backend: b,
        source: src,
        cache: StreamCache(),
        localPathFor: (tr) => 'C:/m/${tr.id}.m4a',
        playableFile: (path) async => path.endsWith('1.m4a') ? Uri.parse('http://127.0.0.1:1/f.m3u8') : null);
    await c.playTracks([t('1'), t('2')]);
    expect(b.log, contains('url:http://127.0.0.1:1/f.m3u8'));
    await c.next();
    expect(b.log, contains('file:C:/m/2.m4a'), reason: 'null means play the file directly');
  });

  test('autoplay_appends_related_when_last_track_starts', () async {
    src.relatedFor['2'] = [t('2'), t('1'), t('3'), t('4')];
    await c.playTracks([t('1'), t('2')], start: 1);
    await tick();
    expect(src.relatedIds, ['2']);
    expect(c.queue, [t('1'), t('2'), t('3'), t('4')], reason: 'tracks already queued skipped');
    b.complete();
    await tick();
    expect(c.current, t('3'));
    expect(b.isPlaying, isTrue);
  });

  test('autoplay_not_before_last_track', () async {
    src.relatedFor['1'] = [t('9')];
    await c.playTracks([t('1'), t('2')]);
    await tick();
    expect(src.relatedIds, isEmpty);
  });

  test('autoplay_off_or_repeat_keeps_queue', () async {
    src.relatedFor['1'] = [t('9')];
    c.setAutoplay(false);
    expect(c.value.autoplay, isFalse);
    await c.playTracks([t('1')]);
    await tick();
    c.setAutoplay(true);
    c.setRepeat(PlayRepeat.all);
    await c.jumpTo(0);
    await tick();
    expect(src.relatedIds, isEmpty);
    expect(c.queue, [t('1')]);
  });

  test('autoplay_failure_keeps_playing', () async {
    c = PlayerController(backend: b, source: _ThrowingRelated(), cache: StreamCache());
    await c.playTracks([t('1')]);
    await tick();
    expect(c.queue, [t('1')]);
    expect(b.isPlaying, isTrue);
  });

  test('resolve_timeout_reports_error', () async {
    src.gate = Completer<void>();
    c = make(timeout: const Duration(milliseconds: 30));
    await c.playTracks([t('1')]);
    await tick();
    expect(last.playing, isFalse);
    expect(last.error, S.streamError);
    expect(last.errorDetail, contains('TimeoutException'));
    expect(b.log, isEmpty);
  });
}

class _FailSource implements MusicSource {
  @override
  Future<List<Track>> search(String query) async => [];
  @override
  Future<List<Track>> related(String id) async => [];
  @override
  Future<ResolvedStream> resolveStream(String id) async =>
      throw const SourceUnavailableException('x');
}

class _ThrowingRelated extends FakeSource {
  @override
  Future<List<Track>> related(String id) async => throw Exception('offline');
}
