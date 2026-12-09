import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:musiqi_app/source/ejs_solver.dart';

/// Test-only [JsEngine] backed by a `node` child process.
class NodeJsEngine implements JsEngine {
  NodeJsEngine._(this._p) {
    _p.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((l) {
      if (_pending.isNotEmpty) _pending.removeAt(0).complete(l);
    });
  }

  static Future<NodeJsEngine> start() async =>
      NodeJsEngine._(await Process.start('node', ['test/helpers/node_js_host.js']));

  final Process _p;
  final _pending = <Completer<String>>[];

  @override
  Future<String> run(String js) async {
    final c = Completer<String>();
    _pending.add(c);
    _p.stdin.writeln(jsonEncode({'js': js}));
    final res = jsonDecode(await c.future) as Map<String, dynamic>;
    if (res['ok'] != true) throw Exception(res['v']);
    return res['v'] as String;
  }

  void dispose() => _p.kill();
}
