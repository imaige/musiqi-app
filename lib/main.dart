import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/db.dart';
import 'data/library_repo.dart';
import 'download/download_service.dart';
import 'l10n/strings.dart';
import 'library/providers.dart';
import 'lyrics/lyrics.dart';
import 'player/player_setup.dart';
import 'source/ejs_solver.dart';
import 'source/providers.dart';
import 'source/stream_cache.dart';
import 'source/webview_js_engine.dart';
import 'source/youtube_source.dart';
import 'source/yt_assets.dart';
import 'ui/home_shell.dart';
import 'ui/library_track_actions.dart';
import 'ui/theme.dart';
import 'ui/track_actions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  final assets = YtAssets(
    bundled: (n) => rootBundle.loadString('assets/yt/$n'),
    remote: _pagesFile,
    cacheDir: Directory('${docs.path}/yt'),
  );
  unawaited(assets.refresh());
  final source = YoutubeSource.create(
    solver: EjsSolver(WebViewJsEngine(), assets.scripts),
    config: assets.config,
  );
  final cache = StreamCache();
  final repo = await LibraryRepo.open(AppDb.open(), basePath: docs.path);
  final lyrics = LyricsService(getJson: _getJson, cacheDir: Directory('${docs.path}/lyrics'));
  final controller = await setupPlayer(
    source: source,
    cache: cache,
    localPathFor: repo.localPathFor,
    onTrackStarted: (t) {
      repo.addHistory(t);
      // fetched while online, so the lyrics also show offline later
      unawaited(lyrics.forTrack(t));
    },
  );
  final downloads = DownloadService(
    repo: repo,
    source: source,
    fetcher: DioFileFetcher(Dio()),
    baseDir: () async => docs,
    beforeDelete: controller.releaseIfCurrent,
  );
  runApp(ProviderScope(
    overrides: [
      musicSourceProvider.overrideWithValue(source),
      streamCacheProvider.overrideWithValue(cache),
      playerControllerProvider.overrideWithValue(controller),
      libraryRepoProvider.overrideWithValue(repo),
      downloadServiceProvider.overrideWithValue(downloads),
      trackActionsProvider.overrideWithValue(const LibraryTrackActions()),
      lyricsServiceProvider.overrideWithValue(lyrics),
    ],
    child: const MusiqiApp(),
  ));
}

/// Fresh YouTube helper files published with each release (GitHub Pages).
Future<String?> _pagesFile(String name) async {
  final r = await Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 15),
    responseType: ResponseType.plain,
  )).get<String>('https://imaige.github.io/musiqi-app/yt/$name');
  return r.statusCode == 200 ? r.data : null;
}

final _lyricsDio = Dio(BaseOptions(
  connectTimeout: const Duration(seconds: 8),
  receiveTimeout: const Duration(seconds: 12),
  validateStatus: (s) => s != null && s < 500,
));

Future<Object?> _getJson(Uri url) async {
  final r = await _lyricsDio.getUri<Object?>(url);
  return r.statusCode == 200 ? r.data : null;
}

class MusiqiApp extends StatelessWidget {
  const MusiqiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const HomeShell(),
    );
  }
}
