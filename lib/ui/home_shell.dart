import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import 'mini_player.dart';
import 'search_screen.dart';

/// Bottom navigation + mini player. Home and Library screens are wired
/// in by later tasks through [homeTabs].
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 1;

  @override
  Widget build(BuildContext context) {
    final tabs = homeTabs();
    return Scaffold(
      body: IndexedStack(index: _tab, children: tabs),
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

List<Widget> homeTabs() => const [
      Center(child: Text(S.navHome)),
      SearchScreen(),
      Center(child: Text(S.navLibrary)),
    ];
