import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/track.dart';
import 'package:musiqi_app/source/youtube_source.dart';

class FakeFetcher implements StreamFetcher {
  FakeFetcher(this.byClient);
  final Map<String, Object> byClient; // List<AudioCandidate> or Exception
  final calls = <String>[];
  @override
  Future<List<AudioCandidate>> candidates(String id, String client) async {
    calls.add(client);
    final v = byClient[client];
    if (v is Exception) throw v;
    return (v as List<AudioCandidate>?) ?? [];
  }
}

AudioCandidate cand(String container, int bitrate, {String? url}) => AudioCandidate(
      url: Uri.parse(url ??
          'https://rr1.googlevideo.com/videoplayback?expire=${DateTime.now().add(const Duration(hours: 6)).millisecondsSinceEpoch ~/ 1000}&b=$bitrate'),
      container: container,
      mimeType: container == 'mp4' ? 'audio/mp4' : 'audio/webm',
      bitrate: bitrate,
      sizeBytes: 1000,
    );

void main() {
  final fixture = jsonDecode(File('test/fixtures/ytm_search.json').readAsStringSync())
      as Map<String, dynamic>;

  group('search', () {
    test('search_maps_results', () async {
      final src = YoutubeSource(searchApi: (q) async => fixture, fetcher: FakeFetcher({}));
      final r = await src.search('Miri Yusif');
      expect(r, hasLength(3));
      expect(r.first, isA<Track>());
      expect(r.first.id, 'M6QL8kT4DGY');
      expect(r.first.source, 'yt');
      expect(r.first.title, 'Üzbəüz');
      expect(r.first.artist, 'Miri Yusif');
      expect(r.first.duration, const Duration(minutes: 2, seconds: 50));
      expect(r.first.thumbUrl, contains('w544-h544'));
    });

    test('search_edge_inputs', () async {
      final queries = <String>[];
      final src = YoutubeSource(
          searchApi: (q) async {
            queries.add(q);
            return q == 'yoxdur' ? <String, dynamic>{} : fixture;
          },
          fetcher: FakeFetcher({}));
      expect(await src.search(''), isEmpty);
      expect(await src.search('   '), isEmpty);
      expect(queries, isEmpty);
      expect(await src.search('yoxdur'), isEmpty);
      await src.search('  Sevda Ələkbərzadə ');
      expect(queries.last, 'Sevda Ələkbərzadə');
    });
  });

  group('resolveStream', () {
    test('resolve_prefers_mp4_audio', () async {
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          fetcher: FakeFetcher({
            'android': [cand('webm', 160000), cand('mp4', 48000), cand('mp4', 128000)]
          }));
      final s = await src.resolveStream('x');
      expect(s.mimeType, 'audio/mp4');
      expect(s.url.queryParameters['b'], '128000');
      expect(s.expiresAt.isBefore(DateTime.now().add(const Duration(minutes: 61))), isTrue);
    });

    test('resolve_falls_back_clients', () async {
      final f = FakeFetcher({
        'android': Exception('403'),
        'androidSdkless': [cand('mp4', 128000)],
      });
      final src = YoutubeSource(searchApi: (q) async => fixture, fetcher: f);
      final s = await src.resolveStream('x');
      expect(s.mimeType, 'audio/mp4');
      expect(f.calls, ['android', 'androidSdkless']);
    });

    test('resolve_all_fail_throws_SourceUnavailable', () async {
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          fetcher: FakeFetcher({
            'android': Exception('403'),
            'androidSdkless': [cand('webm', 160000)],
          }));
      expect(() => src.resolveStream('x'), throwsA(isA<SourceUnavailableException>()));
    });

    test('expiry_uses_url_param_when_sooner', () async {
      final soon = DateTime.now().add(const Duration(minutes: 20));
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          fetcher: FakeFetcher({
            'android': [
              cand('mp4', 1,
                  url: 'https://x/videoplayback?expire=${soon.millisecondsSinceEpoch ~/ 1000}')
            ]
          }));
      final s = await src.resolveStream('x');
      expect(s.expiresAt.difference(soon).inSeconds.abs() <= 1, isTrue);
    });
  });
}
