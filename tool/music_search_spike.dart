// Risk check part 2: YouTube Music "songs" search via InnerTube (WEB_REMIX),
// then audio stream check per client for the top songs.
// Run: dart run tool/music_search_spike.dart
import 'dart:convert';
import 'dart:io';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const songsParam = 'EgWKAQIIAWoMEA4QChADEAQQCRAF';

Future<List<Map<String, String>>> musicSearch(HttpClient http, String q) async {
  final req = await http.postUrl(Uri.parse(
      'https://music.youtube.com/youtubei/v1/search?prettyPrint=false'));
  req.headers.contentType = ContentType.json;
  req.headers.set('Origin', 'https://music.youtube.com');
  req.headers.set('User-Agent',
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36');
  req.write(jsonEncode({
    'context': {
      'client': {'clientName': 'WEB_REMIX', 'clientVersion': '1.20241127.01.00', 'hl': 'en'}
    },
    'query': q,
    'params': songsParam,
  }));
  final res = await req.close();
  final body = jsonDecode(await res.transform(utf8.decoder).join()) as Map;
  final out = <Map<String, String>>[];
  final sections = body['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]
      ?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List? ?? [];
  for (final s in sections) {
    final items = s['musicShelfRenderer']?['contents'] as List? ?? [];
    for (final it in items) {
      final r = it['musicResponsiveListItemRenderer'];
      if (r == null) continue;
      final cols = r['flexColumns'] as List;
      final titleRun = cols[0]['musicResponsiveListItemFlexColumnRenderer']['text']['runs'][0];
      final id = titleRun['navigationEndpoint']?['watchEndpoint']?['videoId'] ??
          r['playlistItemData']?['videoId'];
      final sub = (cols[1]['musicResponsiveListItemFlexColumnRenderer']['text']['runs'] as List)
          .map((e) => e['text'])
          .join();
      if (id != null) out.add({'id': id, 'title': titleRun['text'], 'sub': sub});
    }
  }
  return out;
}

Future<void> main() async {
  final http = HttpClient();
  final yt = YoutubeExplode();
  final clients = {
    'android': YoutubeApiClient.android,
    'androidVr': YoutubeApiClient.androidVr,
    'ios': YoutubeApiClient.ios,
    'androidSdkless': YoutubeApiClient.androidSdkless,
  };
  final score = {for (final k in clients.keys) k: 0};
  var total = 0;
  for (final q in ['Sami Yusuf Hasbi Rabbi', 'Coldplay Yellow', 'Miri Yusif', 'Sevda Ələkbərzadə', 'Tarkan Simarik']) {
    final res = await musicSearch(http, q);
    stdout.writeln('\n[$q] ${res.length} songs');
    for (final r in res.take(2)) {
      total++;
      stdout.writeln('  ${r['title']} | ${r['sub']} | ${r['id']}');
      for (final e in clients.entries) {
        try {
          final m = await yt.videos.streams
              .getManifest(r['id'], ytClients: [e.value], requireWatchPage: false);
          final mp4 = m.audioOnly.where((s) => s.container == StreamContainer.mp4).toList()
            ..sort((a, b) => b.bitrate.compareTo(a.bitrate));
          if (mp4.isEmpty) {
            stdout.writeln('    ${e.key}: no mp4');
            continue;
          }
          final rq = await http.getUrl(mp4.first.url);
          rq.headers.set('Range', 'bytes=0-65535');
          final rs = await rq.close();
          await rs.drain();
          final ok = rs.statusCode == 200 || rs.statusCode == 206;
          if (ok) score[e.key] = score[e.key]! + 1;
          stdout.writeln('    ${e.key}: HTTP ${rs.statusCode} ${ok ? "OK" : "FAIL"}');
        } catch (err) {
          stdout.writeln('    ${e.key}: ERR ${err.runtimeType}');
        }
      }
    }
  }
  stdout.writeln('\nSCORE of $total: $score');
  yt.close();
  http.close();
}
