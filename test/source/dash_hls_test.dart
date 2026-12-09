import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/dash_hls.dart';
import 'package:musiqi_app/source/music_source.dart';

// First 1200 bytes of a real YouTube itag 140 stream (3651702 bytes, 225.47 s):
// ftyp 24, moov 644, sidx 308, then moof.
final head = File('test/fixtures/yt_audio_head.bin').readAsBytesSync();
final url = Uri.parse('https://r1.example/videoplayback?id=x&itag=140&n=abc');

void main() {
  group('parseDashIndex', () {
    test('reads_init_and_segments_from_sidx', () {
      final idx = parseDashIndex(head)!;
      expect(idx.initLength, 668);
      expect(idx.segments, hasLength(23));
      expect(idx.segments.first.offset, 976);
      for (var i = 1; i < idx.segments.length; i++) {
        final p = idx.segments[i - 1];
        expect(idx.segments[i].offset, p.offset + p.size);
      }
      final last = idx.segments.last;
      expect(last.offset + last.size, 3651702);
      final total = idx.segments.fold<double>(0, (a, s) => a + s.seconds);
      expect(total, closeTo(225.47, 0.1));
    });

    test('null_for_non_dash_or_truncated', () {
      expect(parseDashIndex(Uint8List.fromList(List.filled(64, 0))), isNull);
      expect(parseDashIndex(head.sublist(0, 700)), isNull, reason: 'sidx cut off');
    });

    test('needed_bytes_reports_sidx_end', () {
      expect(dashHeaderEnd(head.sublist(0, 700)), 976);
      expect(dashHeaderEnd(Uint8List.fromList(List.filled(64, 0))), isNull);
    });
  });

  test('hls_playlist_maps_segments_to_byte_ranges', () {
    final m3u8 = buildHlsPlaylist(url, parseDashIndex(head)!);
    final lines = m3u8.split('\n');
    expect(lines.first, '#EXTM3U');
    expect(m3u8, contains('#EXT-X-PLAYLIST-TYPE:VOD'));
    expect(m3u8, contains('#EXT-X-MAP:URI="$url",BYTERANGE="668@0"'));
    expect(lines.where((l) => l.startsWith('#EXTINF:')), hasLength(23));
    final firstRange = lines.firstWhere((l) => l.startsWith('#EXT-X-BYTERANGE:'));
    expect(firstRange, endsWith('@976'));
    expect(lines[lines.indexOf(firstRange) + 1], url.toString());
    final target = int.parse(lines.firstWhere((l) => l.startsWith('#EXT-X-TARGETDURATION:')).split(':')[1]);
    final maxSeg = parseDashIndex(head)!.segments.map((s) => s.seconds).reduce((a, b) => a > b ? a : b);
    expect(target, greaterThanOrEqualTo(maxSeg.ceil()));
    expect(m3u8.trimRight(), endsWith('#EXT-X-ENDLIST'));
  });

  group('HlsAdapter', () {
    late HlsAdapter a;
    late List<String> ranges;
    Uint8List Function(int from, int to) serve = (f, t) => head.sublist(f, t + 1 > head.length ? head.length : t + 1);

    setUp(() {
      ranges = [];
      serve = (f, t) => head.sublist(f, t + 1 > head.length ? head.length : t + 1);
      a = HlsAdapter(getRange: (u, from, to) async {
        ranges.add('$from-$to');
        return serve(from, to);
      });
    });
    tearDown(() => a.close());

    ResolvedStream rs() => ResolvedStream(url: url, mimeType: 'audio/mp4', expiresAt: DateTime(2100));

    test('serves_playlist_on_loopback', () async {
      final local = await a.playable(rs());
      expect(local.host, '127.0.0.1');
      final c = HttpClient();
      final res = await (await c.getUrl(local)).close();
      final body = await res.transform(utf8.decoder).join();
      c.close();
      expect(res.statusCode, 200);
      expect(res.headers.contentType.toString(), contains('mpegurl'));
      expect(body, contains('BYTERANGE="668@0"'));
    });

    test('fetches_more_when_sidx_is_beyond_first_read', () async {
      a = HlsAdapter(
          headBytes: 700,
          getRange: (u, from, to) async {
            ranges.add('$from-$to');
            return serve(from, to);
          });
      await a.playable(rs());
      expect(ranges, ['0-699', '0-975']);
    });

    test('falls_back_to_direct_url_when_not_dash', () async {
      serve = (f, t) => Uint8List(64);
      expect(await a.playable(rs()), url);
    });

    test('falls_back_to_direct_url_on_network_error', () async {
      a = HlsAdapter(getRange: (u, f, t) async => throw const SocketException('down'));
      expect(await a.playable(rs()), url);
    });
  });

  group('HlsAdapter.playableFile', () {
    late HlsAdapter a;
    late File f;
    setUp(() {
      a = HlsAdapter(getRange: (u, x, y) async => throw UnimplementedError());
      f = File('${Directory.systemTemp.createTempSync('hls').path}/s.m4a');
      final raf = f.openSync(mode: FileMode.write)
        ..writeFromSync(head)
        ..setPositionSync(3651701)
        ..writeByteSync(7);
      raf.closeSync();
    });
    tearDown(() => a.close());

    Future<(int, List<int>, String)> get(Uri u, [String? range]) async {
      final c = HttpClient();
      final req = await c.getUrl(u);
      if (range != null) req.headers.set('Range', range);
      final res = await req.close();
      final b = <int>[];
      await for (final x in res) {
        b.addAll(x);
      }
      c.close();
      return (res.statusCode, b, res.headers.value('content-range') ?? '');
    }

    test('serves_playlist_and_file_ranges_on_loopback', () async {
      final local = (await a.playableFile(f.path))!;
      final (code, body, _) = await get(local);
      expect(code, 200);
      final m3u8 = String.fromCharCodes(body);
      final seg = m3u8.split('\n').firstWhere((l) => l.startsWith('http://127.0.0.1'));
      expect(m3u8, contains('#EXT-X-MAP:URI="$seg",BYTERANGE="668@0"'));
      final (c2, part, cr) = await get(Uri.parse(seg), 'bytes=976-983');
      expect(c2, 206);
      expect(cr, 'bytes 976-983/3651702');
      expect(String.fromCharCodes(part.sublist(4, 8)), 'moof');
      final (c3, tail, _) = await get(Uri.parse(seg), 'bytes=3651700-');
      expect(c3, 206);
      expect(tail, [0, 7]);
    });

    test('null_for_non_dash_file', () async {
      f.writeAsBytesSync(List.filled(2000, 0));
      expect(await a.playableFile(f.path), isNull);
    });
  });
}
