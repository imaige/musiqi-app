// Risk check (plan Task 2): which YouTube clients give playable mp4/AAC
// audio WITHOUT a JS challenge solver (iOS has no deno).
// Run: dart run tool/source_spike.dart
import 'dart:io';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

final clients = <String, YoutubeApiClient>{
  'androidVr': YoutubeApiClient.androidVr,
  'ios': YoutubeApiClient.ios,
  'androidSdkless': YoutubeApiClient.androidSdkless,
  'androidMusic': YoutubeApiClient.androidMusic,
  'android': YoutubeApiClient.android,
  'tv': YoutubeApiClient.tv,
  'safari': YoutubeApiClient.safari,
  'mweb': YoutubeApiClient.mweb,
};

Future<void> main() async {
  final yt = YoutubeExplode();
  final http = HttpClient();
  final queries = ['Sami Yusuf Hasbi Rabbi', 'Coldplay Yellow', 'Miri Yusif Yagis'];
  final score = <String, int>{for (final k in clients.keys) k: 0};

  for (final q in queries) {
    final results = await yt.search.search(q);
    if (results.isEmpty) {
      stdout.writeln('[$q] NO RESULTS');
      continue;
    }
    final v = results.first;
    stdout.writeln('\n[$q] -> ${v.title} | ${v.author} | ${v.duration} | ${v.id}');
    for (final e in clients.entries) {
      try {
        final m = await yt.videos.streams
            .getManifest(v.id, ytClients: [e.value], requireWatchPage: false);
        final mp4 = m.audioOnly.where((s) => s.container == StreamContainer.mp4).toList();
        if (mp4.isEmpty) {
          stdout.writeln('  ${e.key}: no mp4 audio (audioOnly=${m.audioOnly.length})');
          continue;
        }
        mp4.sort((a, b) => b.bitrate.compareTo(a.bitrate));
        final s = mp4.first;
        final req = await http.getUrl(s.url);
        req.headers.set('Range', 'bytes=0-262143');
        final res = await req.close();
        final bytes = await res.fold<int>(0, (n, c) => n + c.length);
        final ok = res.statusCode == 200 || res.statusCode == 206;
        if (ok && bytes > 0) score[e.key] = score[e.key]! + 1;
        stdout.writeln('  ${e.key}: mp4 ${s.bitrate} ${s.codec.mimeType} '
            'HTTP ${res.statusCode} bytes=$bytes ${ok ? "OK" : "FAIL"}');
      } catch (err) {
        stdout.writeln('  ${e.key}: ERROR ${err.toString().split('\n').first}');
      }
    }
  }
  stdout.writeln('\nSCORE (of ${queries.length}): $score');
  yt.close();
  http.close();
}
