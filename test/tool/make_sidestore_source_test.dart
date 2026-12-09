import 'package:flutter_test/flutter_test.dart';

import '../../tool/make_sidestore_source.dart';

void main() {
  const base = 'https://imaige.github.io/musiqi-app';

  test('builds_new_source', () {
    final s = buildSource(
      old: null,
      version: '1.0.7',
      build: 7,
      downloadUrl: 'https://github.com/imaige/musiqi-app/releases/download/v1.0.7/MusiqiApp.ipa',
      size: 12345,
      date: '2026-12-09',
      pagesBase: base,
    );
    expect(s['name'], 'MusiqiApp');
    expect(s['identifier'], 'az.musiqiapp.source');
    expect(s['sourceURL'], '$base/source.json');
    final app = (s['apps'] as List).single as Map;
    expect(app['bundleIdentifier'], 'az.musiqiapp.player');
    expect(app['iconURL'], '$base/icon.png');
    expect(app['appPermissions'], isA<Map>());
    final v = (app['versions'] as List).single as Map;
    expect(v['version'], '1.0.7');
    expect(v['buildVersion'], '7');
    expect(v['date'], '2026-12-09');
    expect(v['size'], 12345);
    expect(v['downloadURL'], endsWith('v1.0.7/MusiqiApp.ipa'));
  });

  test('keeps_previous_versions_newest_first_max_10', () {
    Map<String, dynamic>? s;
    for (var i = 1; i <= 12; i++) {
      s = buildSource(
          old: s,
          version: '1.0.$i',
          build: i,
          downloadUrl: 'u$i',
          size: i,
          date: '2026-12-09',
          pagesBase: base);
    }
    final versions = ((s!['apps'] as List).single as Map)['versions'] as List;
    expect(versions, hasLength(10));
    expect((versions.first as Map)['version'], '1.0.12');
    expect((versions.last as Map)['version'], '1.0.3');
  });

  test('same_version_replaced_not_duplicated', () {
    var s = buildSource(
        old: null, version: '1.0.1', build: 1, downloadUrl: 'a', size: 1, date: 'd', pagesBase: base);
    s = buildSource(
        old: s, version: '1.0.1', build: 1, downloadUrl: 'b', size: 2, date: 'd', pagesBase: base);
    final versions = ((s['apps'] as List).single as Map)['versions'] as List;
    expect(versions, hasLength(1));
    expect((versions.single as Map)['downloadURL'], 'b');
  });
}
