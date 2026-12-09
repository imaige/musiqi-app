@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/youtube_source.dart';

void main() {
  test('live_search_and_resolve', () async {
    final src = YoutubeSource.create();
    final r = await src.search('Coldplay Yellow');
    expect(r, isNotEmpty);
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
  }, timeout: const Timeout(Duration(minutes: 2)));
}
