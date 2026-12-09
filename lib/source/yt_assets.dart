import 'dart:convert';
import 'dart:io';

import 'ejs_solver.dart';
import 'tv_client.dart';

/// YouTube helper files: TV client constants (`config.json`) and the EJS
/// solver scripts. Bundled in the app (`assets/yt/`); a newer `rev`
/// published on GitHub Pages is downloaded by [refresh] and used from the
/// next app start, so YouTube changes need no reinstall.
class YtAssets {
  YtAssets({required this.bundled, required this.remote, required this.cacheDir});

  static const files = ['config.json', 'lib.min.js', 'core.min.js'];

  final Future<String> Function(String name) bundled;
  final Future<String?> Function(String name) remote;
  final Directory cacheDir;

  Future<bool>? _useCache;

  static int _rev(String json) {
    try {
      return (jsonDecode(json) as Map)['rev'] as int? ?? 0;
    } catch (_) {
      return -1;
    }
  }

  File _cached(String name) => File('${cacheDir.path}/$name');

  Future<bool> _cacheActive() => _useCache ??= () async {
        try {
          if (!files.every((f) => _cached(f).existsSync())) return false;
          final c = _rev(await _cached('config.json').readAsString());
          return c > _rev(await bundled('config.json'));
        } catch (_) {
          return false;
        }
      }();

  Future<String> _read(String name) async =>
      await _cacheActive() ? _cached(name).readAsString() : bundled(name);

  Future<TvClientConfig> config() async {
    try {
      final j = jsonDecode(await _read('config.json')) as Map<String, dynamic>;
      return TvClientConfig.fromJson(j['tv'] as Map<String, dynamic>);
    } catch (_) {
      return TvClientConfig.fallback;
    }
  }

  Future<EjsScripts> scripts() async =>
      EjsScripts(lib: await _read('lib.min.js'), core: await _read('core.min.js'));

  /// Downloads the published files when their `rev` is newer than what is
  /// active. Never throws.
  Future<void> refresh() async {
    try {
      final cfg = await remote('config.json');
      if (cfg == null) return;
      final active = _rev(await _read('config.json'));
      if (_rev(cfg) <= active) return;
      final lib = await remote('lib.min.js');
      final core = await remote('core.min.js');
      if (lib == null || core == null || lib.isEmpty || core.isEmpty) return;
      await cacheDir.create(recursive: true);
      // config.json last: it marks the set complete.
      await _cached('lib.min.js').writeAsString(lib);
      await _cached('core.min.js').writeAsString(core);
      await _cached('config.json').writeAsString(cfg);
    } catch (_) {
      // offline or bad data: keep what we have
    }
  }
}
