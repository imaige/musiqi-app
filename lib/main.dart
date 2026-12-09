import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'player/player_setup.dart';
import 'source/providers.dart';
import 'source/stream_cache.dart';
import 'source/youtube_source.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final source = YoutubeSource.create();
  final cache = StreamCache();
  final controller = await setupPlayer(source: source, cache: cache);
  runApp(ProviderScope(
    overrides: [
      musicSourceProvider.overrideWithValue(source),
      streamCacheProvider.overrideWithValue(cache),
      playerControllerProvider.overrideWithValue(controller),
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
