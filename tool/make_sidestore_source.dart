// Builds the SideStore/AltStore source JSON for a new release.
// Usage (CI):
//   dart run tool/make_sidestore_source.dart --old old.json --version 1.0.7 \
//     --build 7 --url <ipa url> --size <bytes> --date 2026-12-09 \
//     --pages https://<user>.github.io/musiqi-app --out source.json
import 'dart:convert';
import 'dart:io';

const _maxVersions = 10;

Map<String, dynamic> buildSource({
  required Map<String, dynamic>? old,
  required String version,
  required int build,
  required String downloadUrl,
  required int size,
  required String date,
  required String pagesBase,
}) {
  final oldApps = (old?['apps'] as List?) ?? const [];
  final oldVersions = oldApps.isEmpty
      ? const <dynamic>[]
      : ((oldApps.first as Map)['versions'] as List? ?? const []);
  final versions = <Map<String, dynamic>>[
    {
      'version': version,
      'buildVersion': '$build',
      'date': date,
      'downloadURL': downloadUrl,
      'size': size,
      'minOSVersion': '15.0',
      'localizedDescription': 'Avtomatik build $version',
    },
    ...oldVersions
        .cast<Map>()
        .where((v) => v['version'] != version)
        .map((v) => Map<String, dynamic>.from(v)),
  ].take(_maxVersions).toList();

  return {
    'name': 'MusiqiApp',
    'identifier': 'az.musiqiapp.source',
    'sourceURL': '$pagesBase/source.json',
    'iconURL': '$pagesBase/icon.png',
    'apps': [
      {
        'name': 'MusiqiApp',
        'bundleIdentifier': 'az.musiqiapp.player',
        'developerName': 'Personal',
        'subtitle': 'Sexsi musiqi platformasi',
        'localizedDescription': 'Axtar, cal, yukle, internetsiz dinle.',
        'iconURL': '$pagesBase/icon.png',
        'tintColor': 'FF6B4A',
        'category': 'entertainment',
        'appPermissions': {'entitlements': <String>[], 'privacy': <String, String>{}},
        'versions': versions,
      }
    ],
    'news': <dynamic>[],
  };
}

void main(List<String> args) {
  String arg(String name) {
    final i = args.indexOf('--$name');
    if (i < 0 || i + 1 >= args.length) {
      stderr.writeln('missing --$name');
      exit(2);
    }
    return args[i + 1];
  }

  final oldPath = arg('old');
  Map<String, dynamic>? old;
  final f = File(oldPath);
  if (f.existsSync()) {
    try {
      old = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    } catch (_) {
      old = null; // first release or broken file
    }
  }
  final out = buildSource(
    old: old,
    version: arg('version'),
    build: int.parse(arg('build')),
    downloadUrl: arg('url'),
    size: int.parse(arg('size')),
    date: arg('date'),
    pagesBase: arg('pages'),
  );
  File(arg('out')).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
}
