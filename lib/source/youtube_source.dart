import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'music_source.dart';
import 'track.dart';
import 'youtube_clients.dart';

/// One audio stream offered by a client.
class AudioCandidate {
  const AudioCandidate({
    required this.url,
    required this.container,
    required this.mimeType,
    required this.bitrate,
    this.sizeBytes,
  });

  final Uri url;
  final String container; // 'mp4' | 'webm' | ...
  final String mimeType;
  final int bitrate; // bits per second
  final int? sizeBytes;
}

/// Gives audio candidates for a video id from one named client.
abstract class StreamFetcher {
  Future<List<AudioCandidate>> candidates(String id, String client);
}

typedef SearchApi = Future<Map<String, dynamic>> Function(String query);

/// YouTube Music search (songs) + YouTube audio streams.
class YoutubeSource implements MusicSource {
  YoutubeSource({required this.searchApi, required this.fetcher, this.onClose});

  factory YoutubeSource.create() {
    final yt = YoutubeExplode();
    final dio = Dio();
    return YoutubeSource(
      searchApi: (q) => ytmSearchRequest(dio, q),
      fetcher: ExplodeStreamFetcher(yt),
      onClose: () {
        yt.close();
        dio.close();
      },
    );
  }

  final SearchApi searchApi;
  final StreamFetcher fetcher;
  final void Function()? onClose;

  @override
  Future<List<Track>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    return parseYtmSongs(await searchApi(q));
  }

  @override
  Future<ResolvedStream> resolveStream(String id) async {
    for (final client in youtubeClientOrder) {
      try {
        final mp4 = (await fetcher.candidates(id, client))
            .where((c) => c.container == 'mp4')
            .toList()
          ..sort((a, b) => b.bitrate.compareTo(a.bitrate));
        if (mp4.isEmpty) continue;
        final best = mp4.first;
        return ResolvedStream(
          url: best.url,
          mimeType: best.mimeType,
          sizeBytes: best.sizeBytes,
          expiresAt: expiryOf(best.url),
        );
      } catch (_) {
        continue;
      }
    }
    throw SourceUnavailableException('no playable stream for $id');
  }

  void close() => onClose?.call();
}

/// Expiry = `expire` URL param, capped at now + 1 hour.
DateTime expiryOf(Uri url) {
  final cap = DateTime.now().add(const Duration(hours: 1));
  final e = int.tryParse(url.queryParameters['expire'] ?? '');
  if (e == null) return cap;
  final t = DateTime.fromMillisecondsSinceEpoch(e * 1000);
  return t.isBefore(cap) ? t : cap;
}

const _songsParam = 'EgWKAQIIAWoMEA4QChADEAQQCRAF';

Future<Map<String, dynamic>> ytmSearchRequest(Dio dio, String q) async {
  final res = await dio.post<Map<String, dynamic>>(
    'https://music.youtube.com/youtubei/v1/search?prettyPrint=false',
    options: Options(headers: {
      'Origin': 'https://music.youtube.com',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36',
    }),
    data: {
      'context': {
        'client': {'clientName': 'WEB_REMIX', 'clientVersion': '1.20241127.01.00', 'hl': 'en'}
      },
      'query': q,
      'params': _songsParam,
    },
  );
  return res.data ?? {};
}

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
  Duration? duration;
  final last = segments.isNotEmpty ? segments.last.trim() : '';
  if (_durationRe.hasMatch(last)) {
    final p = last.split(':').map(int.parse).toList();
    duration = p.length == 3
        ? Duration(hours: p[0], minutes: p[1], seconds: p[2])
        : Duration(minutes: p[0], seconds: p[1]);
  }

  final thumbs = (r['thumbnail']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails']
          as List?) ??
      const [];
  var thumb = thumbs.isEmpty ? '' : thumbs.last['url'] as String;
  thumb = thumb.replaceFirst(RegExp(r'=w\d+-h\d+'), '=w544-h544');

  return Track(
    id: id,
    source: 'yt',
    title: titleRuns[0]['text'] as String,
    artist: artist,
    duration: duration,
    thumbUrl: thumb,
  );
}

/// Real fetcher backed by youtube_explode_dart.
class ExplodeStreamFetcher implements StreamFetcher {
  ExplodeStreamFetcher(this.yt);
  final YoutubeExplode yt;

  static final _clients = <String, YoutubeApiClient>{
    'android': YoutubeApiClient.android,
    'androidSdkless': YoutubeApiClient.androidSdkless,
  };

  @override
  Future<List<AudioCandidate>> candidates(String id, String client) async {
    final c = _clients[client];
    if (c == null) return [];
    final m = await yt.videos.streams.getManifest(id, ytClients: [c], requireWatchPage: false);
    return m.audioOnly
        .map((s) => AudioCandidate(
              url: s.url,
              container: s.container.name,
              mimeType: s.codec.mimeType,
              bitrate: s.bitrate.bitsPerSecond,
              sizeBytes: s.size.totalBytes,
            ))
        .toList();
  }
}
