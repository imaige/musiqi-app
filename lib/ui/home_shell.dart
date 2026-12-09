import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../net/connectivity.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'mini_player.dart';
import 'search_screen.dart';
import 'update_banner.dart';

/// Bottom navigation + mini player + offline banner.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 1;

  @override
  Widget build(BuildContext context) {
    final online = isOnline(ref);
    return Scaffold(
      body: Column(children: [
        const UpdateBanner(),
        if (!online)
          Material(
            color: Colors.orange.shade900,
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: Row(children: [
                  Icon(Icons.cloud_off, size: 16),
                  SizedBox(width: 8),
                  Expanded(child: Text(S.offlineBanner, style: TextStyle(fontSize: 13))),
                ]),
              ),
            ),
          ),
        Expanded(
          child: IndexedStack(index: _tab, children: [
            const HomeScreen(),
            online ? const SearchScreen() : const Center(child: Text(S.searchOffline)),
            const LibraryScreen(),
          ]),
        ),
      ]),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        const MiniPlayer(),
        NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: S.navHome),
            NavigationDestination(icon: Icon(Icons.search), label: S.navSearch),
            NavigationDestination(icon: Icon(Icons.library_music_outlined), label: S.navLibrary),
          ],
        ),
      ]),
    );
  }
}
