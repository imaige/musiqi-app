import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../net/connectivity.dart';
import 'mini_player.dart';
import 'track_list_view.dart';

class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({super.key, required this.id, required this.name});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(playlistTracksProvider(id)).value ?? const [];
    final online = isOnline(ref);
    return Scaffold(
      appBar: AppBar(title: Text(name), actions: [
        IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            await ref.read(libraryRepoProvider).deletePlaylist(id);
            if (context.mounted) Navigator.maybePop(context);
          },
        ),
      ]),
      bottomNavigationBar: const MiniPlayer(),
      body: TrackListView(
        tracks,
        header: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 12, children: [
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text(S.playAll),
              onPressed: tracks.isEmpty ? null : () => playFrom(ref, tracks, 0),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text(S.downloadAll),
              onPressed: tracks.isEmpty || !online
                  ? null
                  : () => ref.read(downloadServiceProvider).downloadAll(tracks),
            ),
          ]),
        ),
      ),
    );
  }
}
