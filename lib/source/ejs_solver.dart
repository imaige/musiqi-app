import 'dart:async';
import 'dart:convert';

/// Runs JavaScript and returns the final expression's value as a string.
/// Global state must persist between calls.
abstract class JsEngine {
  Future<String> run(String js);
}

/// yt-dlp EJS solver scripts (https://github.com/yt-dlp/ejs).
class EjsScripts {
  const EjsScripts({required this.lib, required this.core});
  final String lib;
  final String core;
}

class EjsException implements Exception {
  EjsException(this.message);
  final String message;
  @override
  String toString() => 'EjsException: $message';
}

typedef EjsSolution = ({String? sig, String? n});

/// Solves YouTube `sig` / `n` challenges with EJS in a [JsEngine]. The
/// preprocessed player stays in the engine, so the large player script
/// crosses the bridge once per player version.
class EjsSolver {
  EjsSolver(this.engine, this.loadScripts);

  final JsEngine engine;
  final Future<EjsScripts> Function() loadScripts;
  Future<void>? _setup;
  Future<void> _queue = Future.value();

  static const _helpers = r'''
globalThis.__musiqiPre = globalThis.__musiqiPre || {};
globalThis.__musiqiHas = function (p) { return !!globalThis.__musiqiPre[p]; };
globalThis.__musiqiSolve = function (p, player, reqs) {
  var pre = globalThis.__musiqiPre[p];
  var input = pre
    ? { type: 'preprocessed', preprocessed_player: pre, requests: reqs }
    : { type: 'player', player: player, requests: reqs, output_preprocessed: true };
  var out = jsc.default(input);
  if (out.preprocessed_player) globalThis.__musiqiPre[p] = out.preprocessed_player;
  return JSON.stringify({ type: out.type, error: out.error ? String(out.error) : null, responses: out.responses || [] });
};
''';

  Future<void> _ensureSetup() => _setup ??= () async {
        final s = await loadScripts();
        await engine.run(
            // iOS < 15.4 WebViews lack structuredClone; EJS clones plain ASTs.
            'if (!globalThis.structuredClone) globalThis.structuredClone = function (v) { return JSON.parse(JSON.stringify(v)); };\n'
            '${s.lib}\n'
            'Object.assign(globalThis, lib); globalThis.require = function (n) { return lib[n]; };\n'
            '${s.core}\n$_helpers\nundefined');
      }();

  /// Solves the given challenges. [loadPlayer] is called only when the
  /// engine has no preprocessed copy of [playerPath].
  Future<EjsSolution> solve(String playerPath, Future<String> Function() loadPlayer,
      {String? sig, String? n}) {
    final c = Completer<EjsSolution>();
    _queue = _queue.then((_) async {
      try {
        c.complete(await _solve(playerPath, loadPlayer, sig: sig, n: n));
      } catch (e, st) {
        c.completeError(e, st);
      }
    });
    return c.future;
  }

  Future<EjsSolution> _solve(String playerPath, Future<String> Function() loadPlayer,
      {String? sig, String? n}) async {
    final reqs = [
      if (n != null) {'type': 'n', 'challenges': [n]},
      if (sig != null) {'type': 'sig', 'challenges': [sig]},
    ];
    if (reqs.isEmpty) return (sig: null, n: null);
    try {
      await _ensureSetup();
      // iOS may kill the WebView content process (memory); the page then
      // reloads empty. Rebuild the helpers when they are gone.
      if (await engine.run('typeof globalThis.__musiqiSolve') != 'function') {
        _setup = null;
        await _ensureSetup();
      }
    } catch (e) {
      _setup = null;
      throw EjsException('setup failed: $e');
    }
    final path = jsonEncode(playerPath);
    final has = await engine.run('__musiqiHas($path)') == 'true';
    final player = has ? null : await loadPlayer();
    final raw = await engine.run('__musiqiSolve($path,${jsonEncode(player)},${jsonEncode(reqs)})');
    final Object? out;
    try {
      out = jsonDecode(raw);
    } catch (_) {
      throw EjsException('bad output: ${raw.length > 200 ? raw.substring(0, 200) : raw}');
    }
    if (out is! Map || out['type'] != 'result') {
      throw EjsException('solver error: ${out is Map ? out['error'] : raw}');
    }
    final solved = <String, String>{};
    for (final r in out['responses'] as List? ?? const []) {
      if (r is! Map || r['type'] != 'result') {
        throw EjsException('challenge error: ${r is Map ? r['error'] : r}');
      }
      (r['data'] as Map).forEach((k, v) {
        if (v is String) solved[k as String] = v;
      });
    }
    String? pick(String? challenge) {
      if (challenge == null) return null;
      final v = solved[challenge];
      if (v == null) throw EjsException('no solution for challenge');
      return v;
    }

    return (sig: pick(sig), n: pick(n));
  }
}
