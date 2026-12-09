import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/player/player_controller.dart';
import 'package:musiqi_app/player/player_setup.dart';
import 'package:musiqi_app/source/providers.dart';
import 'package:musiqi_app/source/stream_cache.dart';
import 'package:musiqi_app/ui/theme.dart';

import 'fakes.dart';

class Harness {
  Harness({List<dynamic> results = const []})
      : backend = FakeBackend(),
        source = FakeSource(results: results.cast()) {
    controller = PlayerController(backend: backend, source: source, cache: StreamCache());
  }
  final FakeBackend backend;
  final FakeSource source;
  late final PlayerController controller;

  List<Override> get overrides => [
        musicSourceProvider.overrideWithValue(source),
        playerControllerProvider.overrideWithValue(controller),
      ];

  Future<void> pump(WidgetTester tester, Widget child, {List<Override> extra = const []}) =>
      tester.pumpWidget(ProviderScope(
        overrides: [...overrides, ...extra],
        child: MaterialApp(theme: appTheme(), home: child),
      ));
}
