import 'package:dio/dio.dart';

import 'ejs_solver.dart';
import 'music_source.dart';
import 'track.dart';
import 'tv_client.dart';
import 'tv_resolver.dart';

typedef SearchApi = Future<Map<String, dynamic>> Function(String query);
typedef StreamResolver = Future<ResolvedStream> Function(String id);
typedef NextApi = Future<Map<String, dynamic>> Function(String videoId);

/// YouTube Music search (songs) + YouTube audio streams via the TV client.
class YoutubeSource implements MusicSource {
  YoutubeSource({required this.searchApi, required this.resolver, this.nextApi, this.onClose});

  /// Real source. [solver] runs the EJS challenge solver; [config] gives
  /// the TV client constants.
  factory YoutubeSource.create({
    required EjsSolver solver,
    required Future<TvClientConfig> Function() config,
  }) {
    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ));
    final tv = TvStreamResolver(
      getText: (url, headers) async =>
          (await dio.getUri<String>(url, options: Options(headers: headers, responseType: ResponseType.plain))).data ?? '',
      postJson: (url, headers, body) async =>
          (await dio.postUri<Map<String, dynamic>>(url, data: body, options: Options(headers: headers))).data ?? {},
      solve: solver.solve,
      config: config,
    );
    return YoutubeSource(
      searchApi: (q) => ytmSearchRequest(dio, q),
      nextApi: (id) => ytmNextRequest(dio, id),
      resolver: tv.resolve,
      onClose: dio.close,
    );
  }

  final SearchApi searchApi;
  final StreamResolver resolver;
  final NextApi? nextApi;
  final void Function()? onClose;

  @override
  Future<List<Track>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    return parseYtmSongs(await searchApi(q));
  }

  @override
  Future<ResolvedStream> resolveStream(String id) => resolver(id);

  @override
  Future<List<Track>> related(String id) async {
    final api = nextApi;
    if (api == null) return const [];
    return parseYtmNext(await api(id), seed: id);
  }

  void close() => onClose?.call();
}

const _songsParam = 'EgWKAQIIAWoMEA4QChADEAQQCRAF';

Future<Map<String, dynamic>> _ytmPost(Dio dio, String endpoint, Map<String, dynamic> body) async {
  final res = await dio.post<Map<String, dynamic>>(
    'https://music.youtube.com/youtubei/v1/$endpoint?prettyPrint=false',
    options: Options(headers: {
      'Origin': 'https://music.youtube.com',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36',
    }),
    data: {
      'context': {
        'client': {'clientName': 'WEB_REMIX', 'clientVersion': '1.20241127.01.00', 'hl': 'en'}
      },
      ...body,
    },
  );
  return res.data ?? {};
}

Future<Map<String, dynamic>> ytmSearchRequest(Dio dio, String q) =>
    _ytmPost(dio, 'search', {'query': q, 'params': _songsParam});

/// The song's radio ("up next"), as YouTube Music's player queue shows it.
Future<Map<String, dynamic>> ytmNextRequest(Dio dio, String id) =>
    _ytmPost(dio, 'next', {'videoId': id, 'playlistId': 'RDAMVM$id', 'isAudioOnly': true});

final _durationRe = RegExp(r'^\d{1,2}(:\d{2}){1,2}$');

/// Parses a YouTube Music search response into tracks. Unknown shapes
/// yield an empty list, never throw.
List<Track> parseYtmSongs(Map<String, dynamic> body) {
  final out = <Track>[];
  try {
    final sections = (body['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]
            ?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List?) ??
        const [];
    for (final s in sections) {
      final items = (s['musicShelfRenderer']?['contents'] as List?) ?? const [];
      for (final it in items) {
        final t = _parseItem(it['musicResponsiveListItemRenderer']);
        if (t != null) out.add(t);
      }
    }
  } catch (_) {
    return out;
  }
  return out;
}

Track? _parseItem(dynamic r) {
  if (r == null) return null;
  final cols = r['flexColumns'] as List? ?? const [];
  if (cols.length < 2) return null;
  List runs(int i) =>
      (cols[i]['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs'] as List?) ??
      const [];
  final titleRuns = runs(0);
  if (titleRuns.isEmpty) return null;
  final id = r['playlistItemData']?['videoId'] ??
      titleRuns[0]['navigationEndpoint']?['watchEndpoint']?['videoId'];
  if (id is! String) return null;

  final segments = runs(1).map((e) => e['text'] as String).join().split(' • ');
  final artist = segments.isNotEmpty ? segments.first.trim() : '';
  final last = segments.isNotEmpty ? segments.last.trim() : '';

  return Track(
    id: id,
    source: 'yt',
    title: titleRuns[0]['text'] as String,
    artist: artist,
    duration: _parseDuration(last),
    thumbUrl: _bigThumb(r['thumbnail']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails']),
  );
}

Duration? _parseDuration(String s) {
  if (!_durationRe.hasMatch(s)) return null;
  final p = s.split(':').map(int.parse).toList();
  return p.length == 3
      ? Duration(hours: p[0], minutes: p[1], seconds: p[2])
      : Duration(minutes: p[0], seconds: p[1]);
}

String _bigThumb(dynamic thumbs) {
  final l = thumbs is List ? thumbs : const [];
  final url = l.isEmpty ? '' : l.last['url'] as String;
  return url.replaceFirst(RegExp(r'=w\d+-h\d+'), '=w544-h544');
}

/// Parses a YouTube Music "next" response (the song radio) into tracks,
/// leaving out [seed] itself. Unknown shapes yield an empty list.
List<Track> parseYtmNext(Map<String, dynamic> body, {required String seed}) {
  final out = <Track>[];
  try {
    final items = (body['contents']?['singleColumnMusicWatchNextResultsRenderer']?['tabbedRenderer']
                ?['watchNextTabbedResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']
            ?['musicQueueRenderer']?['content']?['playlistPanelRenderer']?['contents'] as List?) ??
        const [];
    for (final it in items) {
      final r = it['playlistPanelVideoRenderer'];
      if (r == null) continue;
      final id = r['videoId'];
      final title = r['title']?['runs']?[0]?['text'];
      if (id is! String || id == seed || title is! String) continue;
      final byline = ((r['longBylineText']?['runs'] as List?) ?? const [])
          .map((e) => e['text'] as String)
          .join()
          .split(' • ');
      out.add(Track(
        id: id,
        source: 'yt',
        title: title,
        artist: byline.first.trim(),
        duration: _parseDuration((r['lengthText']?['runs']?[0]?['text'] as String?) ?? ''),
        thumbUrl: _bigThumb(r['thumbnail']?['thumbnails']),
      ));
    }
  } catch (_) {
    return out;
  }
  return out;
}
