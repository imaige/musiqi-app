import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../source/track.dart';

/// One timed line of synced lyrics.
class LyricLine {
  const LyricLine(this.at, this.text);
  final Duration at;
  final String text;
}

/// Lyrics of a song: [synced] lines when the source has timings,
/// otherwise only [plain] text.
class Lyrics {
  const Lyrics({this.synced = const [], this.plain = ''});
  final List<LyricLine> synced;
  final String plain;
}

final _stamp = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

/// Parses LRC text into lines sorted by time. A line with several time
/// stamps appears once per stamp; lines without a stamp are skipped.
List<LyricLine> parseLrc(String lrc) {
  final out = <LyricLine>[];
  for (final raw in const LineSplitter().convert(lrc)) {
    final stamps = _stamp.allMatches(raw).toList();
    if (stamps.isEmpty) continue;
    final text = raw.substring(stamps.last.end).trim();
    for (final m in stamps) {
      final frac = m.group(3) ?? '0';
      out.add(LyricLine(
        Duration(
          minutes: int.parse(m.group(1)!),
          seconds: int.parse(m.group(2)!),
          milliseconds: int.parse(frac.padRight(3, '0')),
        ),
        text,
      ));
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// Index of the line sung at [pos], or -1 before the first line.
int lyricIndexAt(List<LyricLine> lines, Duration pos) {
  var lo = 0, hi = lines.length - 1, found = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (lines[mid].at <= pos) {
      found = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return found;
}

/// Song title without "(Official Video)", "[Live]", "feat. X" and the like.
String cleanTitle(String title) => title
    .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '')
    .replaceAll(RegExp(r'\s+(feat\.?|ft\.)\s.*$', caseSensitive: false), '')
    .trim();

/// GET a JSON body; null when the server answers 404.
typedef GetJson = Future<Object?> Function(Uri url);

/// Lyrics from LRCLIB (free, no key), kept on disk so they also show
/// offline for songs played before.
class LyricsService {
  LyricsService({required this.getJson, this.cacheDir});

  final GetJson getJson;
  final Directory? cacheDir;
  final _mem = <String, Lyrics?>{};

  static const _host = 'lrclib.net';

  /// Null when nothing was found or the network failed. Never throws.
  Future<Lyrics?> forTrack(Track t) async {
    if (_mem.containsKey(t.key)) return _mem[t.key];
    final disk = _readDisk(t);
    if (disk != null) return _mem[t.key] = _toLyrics(disk);
    try {
      final hit = await _find(t);
      if (hit == null) return _mem[t.key] = null;
      _writeDisk(t, hit);
      return _mem[t.key] = _toLyrics(hit);
    } catch (_) {
      return null; // not remembered: try again next time
    }
  }

  Future<Map<String, dynamic>?> _find(Track t) async {
    final title = cleanTitle(t.title);
    final d = t.duration;
    if (d != null) {
      final got = await getJson(Uri.https(_host, '/api/get', {
        'artist_name': t.artist,
        'track_name': title,
        'duration': '${d.inSeconds}',
      }));
      if (got is Map<String, dynamic> && _hasText(got)) return got;
    }
    final list = await getJson(Uri.https(_host, '/api/search', {
      'track_name': title,
      'artist_name': t.artist,
    }));
    if (list is! List) return null;
    final rows = list.whereType<Map<String, dynamic>>().where(_hasText).toList();
    if (rows.isEmpty) return null;
    bool close(Map<String, dynamic> r) {
      final rd = r['duration'];
      return d == null || (rd is num && (rd - d.inSeconds).abs() <= 5);
    }

    bool synced(Map<String, dynamic> r) => (r['syncedLyrics'] as String?)?.isNotEmpty ?? false;
    return rows.where((r) => close(r) && synced(r)).firstOrNull ??
        rows.where(close).firstOrNull ??
        rows.where(synced).firstOrNull ??
        rows.first;
  }

  static bool _hasText(Map<String, dynamic> r) =>
      ((r['syncedLyrics'] as String?)?.isNotEmpty ?? false) ||
      ((r['plainLyrics'] as String?)?.isNotEmpty ?? false);

  static Lyrics _toLyrics(Map<String, dynamic> r) => Lyrics(
        synced: parseLrc((r['syncedLyrics'] as String?) ?? ''),
        plain: (r['plainLyrics'] as String?) ?? '',
      );

  File? _file(Track t) {
    final dir = cacheDir;
    return dir == null ? null : File('${dir.path}/${t.key}.json');
  }

  Map<String, dynamic>? _readDisk(Track t) {
    try {
      final f = _file(t);
      if (f == null || !f.existsSync()) return null;
      return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  void _writeDisk(Track t, Map<String, dynamic> r) {
    try {
      final f = _file(t);
      if (f == null) return;
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(jsonEncode({
        'syncedLyrics': r['syncedLyrics'],
        'plainLyrics': r['plainLyrics'],
      }));
    } catch (_) {
      // cache is best effort
    }
  }
}

/// Overridden in main(); null hides the lyrics button.
final lyricsServiceProvider = Provider<LyricsService?>((ref) => null);

final lyricsProvider = FutureProvider.family<Lyrics?, Track>(
    (ref, t) async => ref.watch(lyricsServiceProvider)?.forTrack(t));
