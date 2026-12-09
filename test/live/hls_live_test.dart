@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/dash_hls.dart';
import 'package:musiqi_app/source/ejs_solver.dart';
import 'package:musiqi_app/source/yt_assets.dart';
import 'package:musiqi_app/source/youtube_source.dart';

import '../helpers/node_js_engine.dart';

Future<Uint8List> getRange(Uri url, int from, int to) async {
  final c = HttpClient();
  try {
    final req = await c.getUrl(url);
    req.headers.set('Range', 'bytes=$from-$to');
    final res = await req.close();
    final b = BytesBuilder();
    await for (final x in res) {
      b.add(x);
    }
    return b.takeBytes();
  } finally {
    c.close(force: true);
  }
}

void main() {
  test('live_hls_segments_start_with_moof', () async {
    final engine = await NodeJsEngine.start();
    final a = YtAssets(
        bundled: (n) async => File('assets/yt/$n').readAsString(),
        remote: (n) async => null,
        cacheDir: Directory.systemTemp.createTempSync('yt'));
    final src = YoutubeSource.create(solver: EjsSolver(engine, a.scripts), config: a.config);
    final s = await src.resolveStream((await src.search('Aygun Kazimova')).first.id);
    final w = s.availableAt!.difference(DateTime.now());
    if (!w.isNegative) await Future<void>.delayed(w);

    final hls = HlsAdapter(getRange: getRange);
    final local = await hls.playable(s);
    expect(local.host, '127.0.0.1', reason: 'stream should be DASH');
    final c = HttpClient();
    final m3u8 = await (await (await c.getUrl(local)).close()).transform(utf8.decoder).join();
    c.close();
    final ranges = [
      for (final l in m3u8.split('\n'))
        if (l.startsWith('#EXT-X-BYTERANGE:'))
          l.substring(17).split('@').map(int.parse).toList()
    ];
    expect(ranges, isNotEmpty);
    for (final i in {0, ranges.length ~/ 2, ranges.length - 1}) {
      final r = ranges[i];
      final b = await getRange(s.url, r[1], r[1] + 7);
      expect(String.fromCharCodes(b.sublist(4, 8)), 'moof', reason: 'segment $i');
    }
    final last = ranges.last;
    expect(last[0] + last[1], s.sizeBytes);
    await hls.close();
    engine.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
