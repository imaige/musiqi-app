import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import 'playlist_picker.dart';
import 'playlist_screen.dart';
import 'track_list_view.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likes = ref.watch(likesProvider).value ?? const [];
    final downloads = ref.watch(downloadsProvider).value ?? const [];
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    return DefaultTabController(
      length: 3,
      child: SafeArea(
        child: Column(children: [
          const TabBar(tabs: [Tab(text: S.likes), Tab(text: S.playlists), Tab(text: S.downloads)]),
          Expanded(
            child: TabBarView(children: [
              TrackListView(likes),
              ListView(children: [
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text(S.newPlaylist),
                  onTap: () async {
                    final name = await askPlaylistName(context);
                    if (name != null) await ref.read(libraryRepoProvider).createPlaylist(name);
                  },
                ),
                for (final p in playlists)
                  ListTile(
                    leading: const Icon(Icons.queue_music),
                    title: Text(p.name),
                    subtitle: Text('${p.count}'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PlaylistScreen(id: p.id, name: p.name))),
                  ),
              ]),
              TrackListView(downloads),
            ]),
          ),
        ]),
      ),
    );
  }
}
