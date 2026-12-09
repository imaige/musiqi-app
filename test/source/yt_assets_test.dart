import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/yt_assets.dart';

String cfg(int rev, {String version = '5.1'}) => jsonEncode({
      'rev': rev,
      'tv': {'clientVersion': version, 'deviceModel': 'M', 'userAgent': 'UA'}
    });

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ytassets'));
  tearDown(() => dir.deleteSync(recursive: true));

  Map<String, String> bundle(int rev) =>
      {'config.json': cfg(rev, version: 'bundled'), 'lib.min.js': 'B_LIB', 'core.min.js': 'B_CORE'};

  YtAssets make(Map<String, String> b, {Map<String, String>? remote, List<String>? asked}) => YtAssets(
        bundled: (n) async => b[n]!,
        remote: (n) async {
          asked?.add(n);
          if (remote == null) throw Exception('offline');
          return remote[n];
        },
        cacheDir: dir,
      );

  test('bundled_used_without_cache', () async {
    final a = make(bundle(1));
    expect((await a.config()).clientVersion, 'bundled');
    final s = await a.scripts();
    expect(s.lib, 'B_LIB');
    expect(s.core, 'B_CORE');
  });

  test('refresh_saves_newer_remote_and_next_load_uses_it', () async {
    final asked = <String>[];
    await make(bundle(1),
            remote: {'config.json': cfg(2, version: 'remote'), 'lib.min.js': 'R_LIB', 'core.min.js': 'R_CORE'},
            asked: asked)
        .refresh();
    expect(asked, containsAll(['config.json', 'lib.min.js', 'core.min.js']));
    final next = make(bundle(1));
    expect((await next.config()).clientVersion, 'remote');
    expect((await next.scripts()).lib, 'R_LIB');
  });

  test('refresh_skips_when_remote_not_newer', () async {
    final asked = <String>[];
    await make(bundle(3), remote: {'config.json': cfg(2)}, asked: asked).refresh();
    expect(asked, ['config.json']);
    expect((await make(bundle(3)).config()).clientVersion, 'bundled');
  });

  test('cache_older_than_bundle_ignored', () async {
    await make(bundle(1),
            remote: {'config.json': cfg(2, version: 'remote'), 'lib.min.js': 'R', 'core.min.js': 'R'})
        .refresh();
    // App update ships rev 5: bundled wins over the rev 2 cache.
    expect((await make(bundle(5)).config()).clientVersion, 'bundled');
  });

  test('refresh_offline_or_partial_is_harmless', () async {
    await make(bundle(1)).refresh(); // throws inside, swallowed
    await make(bundle(1), remote: {'config.json': cfg(9), 'lib.min.js': 'X'}).refresh(); // core missing
    final a = make(bundle(1));
    expect((await a.config()).clientVersion, 'bundled');
    expect((await a.scripts()).lib, 'B_LIB');
  });
}
