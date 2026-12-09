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

  PlayerController make({String? Function(Track)? local}) {
    final pc = PlayerController(
        backend: b, source: src, cache: StreamCache(), localPathFor: local, now: () => clock);
    pc.state.listen((s) => last = s);
    return pc;
  }

  setUp(() {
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
  });

  test('resolve_failure_reports_error', () async {
    final failing = _FailSource();
    c = PlayerController(backend: b, source: failing, cache: StreamCache());
    c.state.listen((s) => last = s);
    await c.playTracks([t('1')]);
    await tick();
    expect(last.playing, isFalse);
    expect(last.error, S.sourceUnavailable);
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
}

class _FailSource implements MusicSource {
  @override
  Future<List<Track>> search(String query) async => [];
  @override
  Future<ResolvedStream> resolveStream(String id) async =>
      throw const SourceUnavailableException('x');
}
