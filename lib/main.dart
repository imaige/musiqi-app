import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/db.dart';
import 'data/library_repo.dart';
import 'download/download_service.dart';
import 'l10n/strings.dart';
import 'library/providers.dart';
import 'player/player_setup.dart';
import 'source/providers.dart';
import 'source/stream_cache.dart';
import 'source/youtube_source.dart';
import 'ui/home_shell.dart';
import 'ui/library_track_actions.dart';
import 'ui/theme.dart';
import 'ui/track_actions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final source = YoutubeSource.create();
  final cache = StreamCache();
  final docs = await getApplicationDocumentsDirectory();
  final repo = await LibraryRepo.open(AppDb.open(), basePath: docs.path);
  final controller = await setupPlayer(
    source: source,
    cache: cache,
    localPathFor: repo.localPathFor,
    onTrackStarted: repo.addHistory,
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
    ],
    child: const MusiqiApp(),
  ));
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
