import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../source/track.dart';

/// Asks for a name. Returns null when cancelled or empty.
Future<String?> askPlaylistName(BuildContext context) async {
  final ctl = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(S.newPlaylist),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: const InputDecoration(hintText: S.playlistName),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text(S.create)),
      ],
    ),
  );
  final n = name?.trim() ?? '';
  return n.isEmpty ? null : n;
}

Future<void> showPlaylistPicker(BuildContext context, WidgetRef ref, Track track) {
  final repo = ref.read(libraryRepoProvider);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final pls = ref.watch(playlistsProvider).value ?? const [];
      return ListView(shrinkWrap: true, children: [
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text(S.newPlaylist),
          onTap: () async {
            final name = await askPlaylistName(ctx);
            if (name == null) return;
            final id = await repo.createPlaylist(name);
            await repo.addToPlaylist(id, track);
            if (ctx.mounted) Navigator.pop(ctx);
          },
        ),
        for (final p in pls)
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(p.name),
            subtitle: Text('${p.count}'),
            onTap: () async {
              await repo.addToPlaylist(p.id, track);
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
      ]);
    }),
  );
}
