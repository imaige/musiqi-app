@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/youtube_source.dart';

void main() {
  test('live_search', () async {
    final src = YoutubeSource.create();
    final r = await src.search('Coldplay Yellow');
    expect(r, isNotEmpty);
    expect(r.first.title, isNotEmpty);
    expect(r.first.duration, isNotNull);
    src.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  // YouTube refuses stream URLs to datacenter IPs (GitHub runners), so CI
  // runs this one as a soft check. It must pass on a home / mobile network.
  test('live_stream', () async {
    final src = YoutubeSource.create();
    final r = await src.search('Coldplay Yellow');
    final s = await src.resolveStream(r.first.id);
    expect(s.mimeType, 'audio/mp4');
    final http = HttpClient();
    final req = await http.getUrl(s.url);
    req.headers.set('Range', 'bytes=0-1023');
    final res = await req.close();
    await res.drain();
    expect(res.statusCode, anyOf(200, 206));
    http.close();
    src.close();
  }, tags: ['live-stream'], timeout: const Timeout(Duration(minutes: 2)));
}
