@Tags(['live'])
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/download/download_service.dart';
import 'package:musiqi_app/source/ejs_solver.dart';
import 'package:musiqi_app/source/yt_assets.dart';
import 'package:musiqi_app/source/youtube_source.dart';

import '../helpers/node_js_engine.dart';

YtAssets _assets() => YtAssets(
      bundled: (n) async => File('assets/yt/$n').readAsString(),
      remote: (n) async => null,
      cacheDir: Directory.systemTemp.createTempSync('yt'),
    );

void main() {
  test('live_search', () async {
    final a = _assets();
    final src = YoutubeSource.create(
        solver: EjsSolver(_NoEngine(), a.scripts), config: a.config);
    final r = await src.search('Coldplay Yellow');
    expect(r, isNotEmpty);
    expect(r.first.title, isNotEmpty);
    expect(r.first.duration, isNotNull);
    src.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('live_related_for_autoplay', () async {
    final a = _assets();
    final src = YoutubeSource.create(
        solver: EjsSolver(_NoEngine(), a.scripts), config: a.config);
    final seed = (await src.search('Coldplay Yellow')).first;
    final r = await src.related(seed.id);
    expect(r.length, greaterThan(5));
    expect(r.map((t) => t.id), isNot(contains(seed.id)));
    expect(r.first.title, isNotEmpty);
    expect(r.first.artist, isNotEmpty);
    src.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  // YouTube refuses stream URLs to datacenter IPs (GitHub runners), so CI
  // runs this one as a soft check. It must pass on a home / mobile network.
  // Needs `node` on PATH (stands in for the app's WebView JS engine).
  test('live_stream_full_length', () async {
    final engine = await NodeJsEngine.start();
    final a = _assets();
    final src = YoutubeSource.create(solver: EjsSolver(engine, a.scripts), config: a.config);
    final r = await src.search('Miri Yusif Uzbeuz');
    final s = await src.resolveStream(r.first.id);
    expect(s.mimeType, startsWith('audio/mp4'));
    expect(s.availableAt, isNotNull);
    final wait = s.availableAt!.difference(DateTime.now());
    if (!wait.isNegative) await Future<void>.delayed(wait);
    final http = HttpClient();
    Future<int> get(String range) async {
      final req = await http.getUrl(s.url);
      req.headers.set('Range', 'bytes=$range');
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    }

    final size = s.sizeBytes!;
    expect(await get('0-1023'), 206);
    expect(await get('1500000-1565535'), 206, reason: 'past the 1 MiB PO-token cut');
    expect(await get('${size - 4096}-${size - 1}'), 206);
    http.close();
    src.close();
    engine.dispose();
  }, tags: ['live-stream'], timeout: const Timeout(Duration(minutes: 3)));

  test('live_download_full_file', () async {
    final engine = await NodeJsEngine.start();
    final a = _assets();
    final src = YoutubeSource.create(solver: EjsSolver(engine, a.scripts), config: a.config);
    final r = await src.search('Aygun Kazimova Gelirem');
    final s = await src.resolveStream(r.first.id);
    final wait = s.availableAt!.difference(DateTime.now());
    if (!wait.isNegative) await Future<void>.delayed(wait);
    final dir = Directory.systemTemp.createTempSync('dl');
    final f = File('${dir.path}/a.m4a');
    await DioFileFetcher(Dio()).fetch(s.url, f, size: s.sizeBytes);
    expect(f.lengthSync(), s.sizeBytes);
    dir.deleteSync(recursive: true);
    src.close();
    engine.dispose();
  }, tags: ['live-stream'], timeout: const Timeout(Duration(minutes: 3)));
}

class _NoEngine implements JsEngine {
  @override
  Future<String> run(String js) => throw UnimplementedError();
}
