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
  final _files = <String, String>{}; // served name -> local path
  var _n = 0;

  Future<Uri> playable(ResolvedStream rs) async {
    try {
      final idx = await _index((from, to) => getRange(rs.url, from, to));
      if (idx == null) return rs.url;
      return await _register(rs.url, idx);
    } catch (_) {
      return rs.url;
    }
  }

  /// Local HLS URL for a downloaded DASH file (AVPlayer misreads their
  /// duration too); null when the file is not DASH or cannot be read.
  Future<Uri?> playableFile(String path) async {
    try {
      final f = File(path);
      final len = await f.length();
      Future<Uint8List> read(int from, int to) async {
        final raf = await f.open();
        try {
          await raf.setPosition(from);
          return await raf.read((to < len ? to + 1 : len) - from);
        } finally {
          await raf.close();
        }
      }

      final idx = await _index(read);
      if (idx == null) return null;
      final server = await _ensureServer();
      final name = 'f${_n++}.m4a';
      _files[name] = path;
      _trim(_files);
      return await _register(Uri.parse('http://127.0.0.1:${server.port}/$name'), idx);
    } catch (_) {
      return null;
    }
  }

  Future<DashIndex?> _index(Future<Uint8List> Function(int from, int to) read) async {
    var head = await read(0, headBytes - 1);
    final need = dashHeaderEnd(head);
    if (need == null) return null;
    if (need > head.length) head = await read(0, need - 1);
    return parseDashIndex(head);
  }

  Future<Uri> _register(Uri media, DashIndex idx) async {
    final server = await _ensureServer();
    final name = 'p${_n++}.m3u8';
    _lists[name] = buildHlsPlaylist(media, idx);
    _trim(_lists);
    return Uri.parse('http://127.0.0.1:${server.port}/$name');
  }

  void _trim(Map<String, String> m) {
    while (m.length > keep) {
      m.remove(m.keys.first);
    }
  }

  Future<HttpServer> _ensureServer() async {
    final s = _server;
    if (s != null) return s;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final name = req.uri.pathSegments.isEmpty ? '' : req.uri.pathSegments.last;
      final res = req.response;
      try {
        final list = _lists[name];
        final file = _files[name];
        if (list != null) {
          res.headers.contentType = ContentType('application', 'vnd.apple.mpegurl', charset: 'utf-8');
          res.write(list);
        } else if (file != null) {
          await _serveFile(req, File(file));
        } else {
          res.statusCode = HttpStatus.notFound;
        }
      } catch (_) {
        res.statusCode = HttpStatus.internalServerError;
      }
      await res.close();
    });
    return _server = server;
  }

  static Future<void> _serveFile(HttpRequest req, File f) async {
    final res = req.response;
    final len = await f.length();
    res.headers
      ..contentType = ContentType('audio', 'mp4')
      ..set(HttpHeaders.acceptRangesHeader, 'bytes');
    final m = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(req.headers.value(HttpHeaders.rangeHeader) ?? '');
    var from = 0, to = len - 1;
    if (m != null) {
      from = int.parse(m.group(1)!);
      if (m.group(2)!.isNotEmpty) to = int.parse(m.group(2)!).clamp(0, len - 1);
      if (from > to) {
        res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        res.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$len');
        return;
      }
      res.statusCode = HttpStatus.partialContent;
      res.headers.set(HttpHeaders.contentRangeHeader, 'bytes $from-$to/$len');
    }
    res.contentLength = to - from + 1;
    await res.addStream(f.openRead(from, to + 1));
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }
}
