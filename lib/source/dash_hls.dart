import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'music_source.dart';

/// One DASH subsegment (moof + mdat) of a YouTube audio stream.
class DashSegment {
  const DashSegment(this.offset, this.size, this.seconds);
  final int offset;
  final int size;
  final double seconds;
}

/// Byte layout of a fragmented MP4: init (ftyp + moov) and the segments
/// listed in its sidx box.
class DashIndex {
  const DashIndex(this.initLength, this.segments);
  final int initLength;
  final List<DashSegment> segments;
}

int _u32(Uint8List b, int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
int _u64(Uint8List b, int o) => _u32(b, o) * 0x100000000 + _u32(b, o + 4);
String _type(Uint8List b, int o) => String.fromCharCodes(b.sublist(o + 4, o + 8));

/// Walks the top-level boxes up to sidx. Returns (moov end, sidx offset,
/// sidx size), or null when the layout is not ftyp/moov/sidx.
(int, int, int)? _layout(Uint8List b) {
  var o = 0;
  int? moovEnd;
  while (o + 8 <= b.length) {
    final size = _u32(b, o);
    if (size < 8) return null;
    final type = _type(b, o);
    if (type == 'moov') moovEnd = o + size;
    if (type == 'sidx') return moovEnd == null ? null : (moovEnd, o, size);
    if (type == 'moof' || type == 'mdat') return null;
    o += size;
  }
  return null;
}

/// How many leading bytes hold ftyp, moov and sidx; null when [b] does not
/// start like a DASH fragmented MP4 (or ends before the sidx header).
int? dashHeaderEnd(Uint8List b) {
  final l = _layout(b);
  return l == null ? null : l.$2 + l.$3;
}

/// Parses the init length and segments; null when [b] is not a complete
/// DASH header.
DashIndex? parseDashIndex(Uint8List b) {
  final l = _layout(b);
  if (l == null) return null;
  final (moovEnd, at, size) = l;
  if (at + size > b.length) return null;
  final version = b[at + 8];
  final timescale = _u32(b, at + 16);
  if (timescale == 0) return null;
  var p = at + 20;
  final int firstOffset;
  if (version == 0) {
    firstOffset = _u32(b, p + 4);
    p += 8;
  } else {
    firstOffset = _u64(b, p + 8);
    p += 16;
  }
  final count = (b[p + 2] << 8) | b[p + 3];
  p += 4;
  if (p + count * 12 > at + size) return null;
  var offset = at + size + firstOffset;
  final segs = <DashSegment>[];
  for (var i = 0; i < count; i++, p += 12) {
    final ref = _u32(b, p);
    if (ref & 0x80000000 != 0) return null; // nested sidx: not used by YouTube
    final len = ref & 0x7fffffff;
    segs.add(DashSegment(offset, len, _u32(b, p + 4) / timescale));
    offset += len;
  }
  return segs.isEmpty ? null : DashIndex(moovEnd, segs);
}

/// HLS media playlist whose segments are byte ranges of [url]. AVPlayer
/// seeks exactly in HLS, unlike in a progressive fragmented MP4.
String buildHlsPlaylist(Uri url, DashIndex idx) {
  final maxSeg = idx.segments.map((s) => s.seconds).reduce((a, b) => a > b ? a : b);
  final sb = StringBuffer()
    ..writeln('#EXTM3U')
    ..writeln('#EXT-X-VERSION:7')
    ..writeln('#EXT-X-TARGETDURATION:${maxSeg.ceil()}')
    ..writeln('#EXT-X-PLAYLIST-TYPE:VOD')
    ..writeln('#EXT-X-INDEPENDENT-SEGMENTS')
    ..writeln('#EXT-X-MAP:URI="$url",BYTERANGE="${idx.initLength}@0"');
  for (final s in idx.segments) {
    sb
      ..writeln('#EXTINF:${s.seconds.toStringAsFixed(3)},')
      ..writeln('#EXT-X-BYTERANGE:${s.size}@${s.offset}')
      ..writeln(url);
  }
  sb.writeln('#EXT-X-ENDLIST');
  return sb.toString();
}

typedef GetRange = Future<Uint8List> Function(Uri url, int from, int to);

/// Turns a YouTube DASH audio URL into a local HLS playlist URL (served on
/// 127.0.0.1). Audio bytes still come straight from YouTube. Falls back to
/// the direct URL whenever the stream is not DASH or the header read fails.
class HlsAdapter {
  HlsAdapter({required this.getRange, this.headBytes = 16384, this.keep = 8});

  final GetRange getRange;
  final int headBytes;
  final int keep; // playlists kept (current + prefetched)

  HttpServer? _server;
  final _lists = <String, String>{};
  var _n = 0;

  Future<Uri> playable(ResolvedStream rs) async {
    try {
      var head = await getRange(rs.url, 0, headBytes - 1);
      final need = dashHeaderEnd(head);
      if (need == null) return rs.url;
      if (need > head.length) head = await getRange(rs.url, 0, need - 1);
      final idx = parseDashIndex(head);
      if (idx == null) return rs.url;
      final server = await _ensureServer();
      final name = 'p${_n++}.m3u8';
      _lists[name] = buildHlsPlaylist(rs.url, idx);
      while (_lists.length > keep) {
        _lists.remove(_lists.keys.first);
      }
      return Uri.parse('http://127.0.0.1:${server.port}/$name');
    } catch (_) {
      return rs.url;
    }
  }

  Future<HttpServer> _ensureServer() async {
    final s = _server;
    if (s != null) return s;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      final body = _lists[req.uri.pathSegments.isEmpty ? '' : req.uri.pathSegments.last];
      final res = req.response;
      if (body == null) {
        res.statusCode = HttpStatus.notFound;
      } else {
        res.headers.contentType = ContentType('application', 'vnd.apple.mpegurl', charset: 'utf-8');
        res.write(body);
      }
      res.close();
    });
    return _server = server;
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }
}
