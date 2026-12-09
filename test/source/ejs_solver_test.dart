import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/ejs_solver.dart';

/// Records scripts; answers like the real JS helpers would.
class FakeEngine implements JsEngine {
  final runs = <String>[];
  final prepared = <String>{};
  Map<String, dynamic> Function(List reqs)? answer;
  bool helpers = false; // set by the setup script, lost on a WebView reset

  /// Simulates iOS killing the WebView content process.
  void reset() {
    helpers = false;
    prepared.clear();
  }

  @override
  Future<String> run(String js) async {
    runs.add(js);
    if (js.contains('globalThis.__musiqiSolve = function')) {
      helpers = true;
      return 'undefined';
    }
    if (js == 'typeof globalThis.__musiqiSolve') return helpers ? 'function' : 'undefined';
    if (!helpers && js.startsWith('__musiqi')) throw Exception('ReferenceError: __musiqi not defined');
    final has = RegExp(r'^__musiqiHas\((.+)\)$').firstMatch(js);
    if (has != null) return prepared.contains(jsonDecode(has.group(1)!)) ? 'true' : 'false';
    final solve = RegExp(r'^__musiqiSolve\((.+)\)$', dotAll: true).firstMatch(js);
    if (solve != null) {
      final args = jsonDecode('[${solve.group(1)!}]') as List;
      prepared.add(args[0] as String);
      final reqs = args[2] as List;
      return jsonEncode(answer?.call(reqs) ??
          {
            'type': 'result',
            'responses': [
              for (final r in reqs)
                {
                  'type': 'result',
                  'data': {for (final c in (r as Map)['challenges'] as List) c: '${r['type']}:$c'}
                }
            ]
          });
    }
    return 'undefined';
  }
}

void main() {
  late FakeEngine engine;
  late EjsSolver solver;
  var playerLoads = 0;

  setUp(() {
    engine = FakeEngine();
    playerLoads = 0;
    solver = EjsSolver(engine, () async => const EjsScripts(lib: 'var lib={};', core: 'var jsc={};'));
    expect(engine.helpers, isFalse);
  });

  Future<String> player() async {
    playerLoads++;
    return 'PLAYER_JS';
  }

  test('solves_sig_and_n', () async {
    final r = await solver.solve('/s/player/a/tv.js', player, sig: 'S1', n: 'N1');
    expect(r.sig, 'sig:S1');
    expect(r.n, 'n:N1');
  });

  test('setup_runs_once_and_player_sent_once_per_path', () async {
    await solver.solve('/s/player/a/tv.js', player, n: 'N1');
    await solver.solve('/s/player/a/tv.js', player, n: 'N2');
    expect(engine.runs.where((s) => s.contains('var jsc={};')), hasLength(1));
    final solves = engine.runs.where((s) => s.startsWith('__musiqiSolve')).toList();
    expect(solves, hasLength(2));
    expect(solves[0], contains('PLAYER_JS'));
    expect(solves[1], isNot(contains('PLAYER_JS')));
    expect(playerLoads, 1);
  });

  test('new_player_path_sends_new_player', () async {
    await solver.solve('/s/player/a/tv.js', player, n: 'N1');
    await solver.solve('/s/player/b/tv.js', player, n: 'N1');
    expect(playerLoads, 2);
  });

  test('only_present_challenges_requested', () async {
    final r = await solver.solve('/p', player, n: 'N1');
    final call = engine.runs.lastWhere((s) => s.startsWith('__musiqiSolve'));
    expect(call, isNot(contains('"sig"')));
    expect(r.sig, isNull);
    final none = await solver.solve('/p', player);
    expect(none.sig, isNull);
    expect(none.n, isNull);
  });

  test('error_result_throws', () async {
    engine.answer = (_) => {'type': 'error', 'error': 'boom'};
    expect(() => solver.solve('/p', player, n: 'N1'), throwsA(isA<EjsException>()));
  });

  test('missing_solution_throws', () async {
    engine.answer = (_) => {
          'type': 'result',
          'responses': [
            {'type': 'result', 'data': {'N1': null}}
          ]
        };
    expect(() => solver.solve('/p', player, n: 'N1'), throwsA(isA<EjsException>()));
  });

  test('rebuilds_after_engine_lost_state', () async {
    await solver.solve('/p', player, n: 'N1');
    engine.reset();
    final r = await solver.solve('/p', player, n: 'N2');
    expect(r.n, 'n:N2');
    expect(engine.runs.where((s) => s.contains('var jsc={};')), hasLength(2));
    expect(playerLoads, 2, reason: 'preprocessed player was lost too');
  });
}
