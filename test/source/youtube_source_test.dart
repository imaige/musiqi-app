import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/track.dart';
import 'package:musiqi_app/source/tv_resolver.dart';
import 'package:musiqi_app/source/youtube_source.dart';

final _rs = ResolvedStream(
    url: Uri.parse('https://r.googlevideo.com/videoplayback?a=1'),
    mimeType: 'audio/mp4',
    expiresAt: DateTime(2030));

Future<ResolvedStream> _resolver(String id) async => _rs;

void main() {
  final fixture = jsonDecode(File('test/fixtures/ytm_search.json').readAsStringSync())
      as Map<String, dynamic>;

  group('search', () {
    test('search_maps_results', () async {
      final src = YoutubeSource(searchApi: (q) async => fixture, resolver: _resolver);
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
          resolver: _resolver);
      expect(await src.search(''), isEmpty);
      expect(await src.search('   '), isEmpty);
      expect(queries, isEmpty);
      expect(await src.search('yoxdur'), isEmpty);
      await src.search('  Sevda Ələkbərzadə ');
      expect(queries.last, 'Sevda Ələkbərzadə');
    });
  });

  group('resolveStream', () {
    test('resolve_delegates_to_resolver', () async {
      final ids = <String>[];
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          resolver: (id) async {
            ids.add(id);
            return _rs;
          });
      expect(await src.resolveStream('M6QL8kT4DGY'), same(_rs));
      expect(ids, ['M6QL8kT4DGY']);
    });

    test('resolve_errors_propagate', () async {
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          resolver: (id) async => throw const SourceUnavailableException('x'));
      expect(() => src.resolveStream('x'), throwsA(isA<SourceUnavailableException>()));
    });
  });

  group('related', () {
    final next = jsonDecode(File('test/fixtures/ytm_next.json').readAsStringSync())
        as Map<String, dynamic>;

    test('related_maps_up_next_without_seed', () async {
      final ids = <String>[];
      final src = YoutubeSource(
          searchApi: (q) async => fixture,
          resolver: _resolver,
          nextApi: (id) async {
            ids.add(id);
            return next;
          });
      final r = await src.related('M6QL8kT4DGY');
      expect(ids, ['M6QL8kT4DGY']);
      expect(r, hasLength(3), reason: 'seed and non-video rows dropped');
      expect(r.first.id, '-uKb4l_P-YI');
      expect(r.first.title, 'Tərki-Dünya');
      expect(r.first.artist, 'Miri Yusif');
      expect(r.first.duration, const Duration(minutes: 3, seconds: 36));
      expect(r.first.thumbUrl, contains('w544-h544'));
    });

    test('related_unknown_shape_is_empty', () async {
      final src = YoutubeSource(
          searchApi: (q) async => fixture, resolver: _resolver, nextApi: (id) async => {'x': 1});
      expect(await src.related('a'), isEmpty);
      expect(parseYtmNext(const {}, seed: 'a'), isEmpty);
    });
  });

  test('expiry_uses_url_param_when_sooner', () {
    final now = DateTime(2026, 12, 9, 12);
    final soon = now.add(const Duration(minutes: 20));
    final u = Uri.parse('https://x/videoplayback?expire=${soon.millisecondsSinceEpoch ~/ 1000}');
    expect(expiryOf(u, now), soon);
    expect(expiryOf(Uri.parse('https://x/y'), now), now.add(const Duration(hours: 1)));
  });
}
