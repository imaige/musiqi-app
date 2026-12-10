import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/lyrics/lyrics.dart';
import 'package:musiqi_app/source/track.dart';

const _track = Track(
    id: 'x1',
    source: 'yt',
    title: 'Yellow (Official Video)',
    artist: 'Coldplay',
    duration: Duration(seconds: 269));

void main() {
  group('lrc', () {
    test('parse_lrc_sorted_with_multi_stamps', () {
      final l = parseLrc('[ar:Coldplay]\n[00:12.50]Look at the stars\n'
          '[00:05.00][01:00.25]Yeah\n\n[00:20]Look how they shine\nno stamp');
      expect(l.map((e) => e.text), ['Yeah', 'Look at the stars', 'Look how they shine', 'Yeah']);
      expect(l.first.at, const Duration(seconds: 5));
      expect(l[1].at, const Duration(seconds: 12, milliseconds: 500));
      expect(l.last.at, const Duration(minutes: 1, milliseconds: 250));
    });

    test('line_index_at_position', () {
      final l = parseLrc('[00:05.00]a\n[00:10.00]b\n[00:15.00]c');
      expect(lyricIndexAt(l, const Duration(seconds: 2)), -1);
      expect(lyricIndexAt(l, const Duration(seconds: 5)), 0);
      expect(lyricIndexAt(l, const Duration(seconds: 12)), 1);
      expect(lyricIndexAt(l, const Duration(minutes: 9)), 2);
      expect(lyricIndexAt(const [], Duration.zero), -1);
    });

    test('clean_title_drops_brackets_and_feat', () {
      expect(cleanTitle('Yellow (Official Video)'), 'Yellow');
      expect(cleanTitle('Song [Live] feat. X'), 'Song');
      expect(cleanTitle('Tərki-Dünya'), 'Tərki-Dünya');
    });
  });

  group('service', () {
    late Directory dir;
    late List<Uri> calls;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('musiqi_lyr');
      calls = [];
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('get_hit_returns_synced_and_caches_on_disk', () async {
      final s = LyricsService(
          getJson: (u) async {
            calls.add(u);
            return {'syncedLyrics': '[00:01.00]Look', 'plainLyrics': 'Look', 'instrumental': false};
          },
          cacheDir: dir);
      final l = (await s.forTrack(_track))!;
      expect(l.synced.single.text, 'Look');
      expect(calls.single.path, '/api/get');
      expect(calls.single.queryParameters,
          {'artist_name': 'Coldplay', 'track_name': 'Yellow', 'duration': '269'});

      // new service, offline: served from disk
      final off = LyricsService(getJson: (u) async => throw const SocketException('x'), cacheDir: dir);
      expect((await off.forTrack(_track))!.synced.single.text, 'Look');
    });

    test('miss_falls_back_to_search_prefers_synced_close_duration', () async {
      final s = LyricsService(
          getJson: (u) async {
            calls.add(u);
            if (u.path == '/api/get') return null; // 404
            return [
              {'duration': 120.0, 'syncedLyrics': '[00:01.00]wrong', 'plainLyrics': 'wrong'},
              {'duration': 270.0, 'syncedLyrics': null, 'plainLyrics': 'plain only'},
              {'duration': 268.0, 'syncedLyrics': '[00:02.00]right', 'plainLyrics': 'right'},
            ];
          },
          cacheDir: dir);
      final l = (await s.forTrack(_track))!;
      expect(l.synced.single.text, 'right');
      expect(calls.map((u) => u.path), ['/api/get', '/api/search']);
      expect(calls.last.queryParameters, {'track_name': 'Yellow', 'artist_name': 'Coldplay'});
    });

    test('plain_only_and_nothing_found', () async {
      var body = <String, dynamic>{'syncedLyrics': null, 'plainLyrics': 'a\nb'};
      final s = LyricsService(getJson: (u) async => u.path == '/api/get' ? body : const [], cacheDir: dir);
      final l = (await s.forTrack(_track))!;
      expect(l.synced, isEmpty);
      expect(l.plain, 'a\nb');

      final none = LyricsService(getJson: (u) async => u.path == '/api/get' ? null : const []);
      expect(await none.forTrack(const Track(id: 'z', source: 'yt', title: 'Q', artist: 'W')), isNull);
    });

    test('network_error_gives_null_not_throw', () async {
      final s = LyricsService(getJson: (u) async => throw const SocketException('down'));
      expect(await s.forTrack(_track), isNull);
    });
  });
}
