import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/data/db.dart';
import 'package:musiqi_app/data/library_repo.dart';
import 'package:musiqi_app/download/download_service.dart';
import 'package:musiqi_app/library/providers.dart';
import 'package:musiqi_app/net/connectivity.dart';
import 'package:musiqi_app/player/player_controller.dart';
import 'package:musiqi_app/player/player_setup.dart';
import 'package:musiqi_app/source/providers.dart';
import 'package:musiqi_app/source/stream_cache.dart';
import 'package:musiqi_app/ui/library_track_actions.dart';
import 'package:musiqi_app/ui/theme.dart';
import 'package:musiqi_app/ui/track_actions.dart';
import 'package:musiqi_app/update/update_checker.dart';
import 'package:musiqi_app/update/update_provider.dart';

import 'fakes.dart';

class InstantFetcher implements FileFetcher {
  int calls = 0;
  @override
  Future<void> fetch(Uri url, File dest, {int? size, void Function(double)? onProgress}) async {
    calls++;
    dest.writeAsBytesSync([1]);
  }
}

class Harness {
  Harness({List<dynamic> results = const [], this.online = true, this.update})
      : backend = FakeBackend(),
        source = FakeSource(results: results.cast()) {
    controller = PlayerController(
        backend: backend,
        source: source,
        cache: StreamCache(),
        localPathFor: (t) => repo?.localPathFor(t));
  }
  final FakeBackend backend;
  final FakeSource source;
  final bool online;
  final UpdateInfo? update;
  late final PlayerController controller;
  LibraryRepo? repo;
  DownloadService? downloads;
  AppDb? db;
  final fetcher = InstantFetcher();

  /// Real in-memory library + download service writing to a temp dir.
  Future<void> withLibrary() async {
    db = AppDb(NativeDatabase.memory());
    repo = await LibraryRepo.open(db!);
    final dir = Directory.systemTemp.createTempSync('musiqi_ui');
    downloads = DownloadService(
        repo: repo!, source: source, fetcher: fetcher, baseDir: () async => dir,
        beforeDelete: controller.releaseIfCurrent);
  }

  List<Override> get overrides => [
        musicSourceProvider.overrideWithValue(source),
        playerControllerProvider.overrideWithValue(controller),
        onlineProvider.overrideWith((ref) => Stream.value(online)),
        updateInfoProvider.overrideWith((ref) async => update),
        if (repo != null) libraryRepoProvider.overrideWithValue(repo!),
        if (downloads != null) downloadServiceProvider.overrideWithValue(downloads!),
        if (repo != null) trackActionsProvider.overrideWithValue(const LibraryTrackActions()),
      ];

  Future<void> pump(WidgetTester tester, Widget child, {List<Override> extra = const []}) =>
      tester.pumpWidget(ProviderScope(
        overrides: [...overrides, ...extra],
        child: MaterialApp(theme: appTheme(), home: child),
      ));

  Future<void> dispose() async => db?.close();
}
