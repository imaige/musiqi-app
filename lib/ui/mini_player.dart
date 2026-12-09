import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../player/player_setup.dart';
import '../player/queue_state.dart';
import 'player_screen.dart';
import 'track_art.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(playerControllerProvider);
    return StreamBuilder<QueueState>(
      stream: c.state,
      initialData: c.value,
      builder: (context, snap) {
        final s = snap.data!;
        final cur = s.current;
        if (cur == null) return const SizedBox.shrink();
        return Material(
          color: const Color(0xFF242424),
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                fullscreenDialog: true, builder: (_) => const PlayerScreen())),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                TrackArt(cur, size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(cur.title,
                          key: const Key('mini-title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(s.error ?? cur.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: s.error != null ? Colors.redAccent : Colors.white60)),
                    ],
                  ),
                ),
                if (s.loading)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else
                  IconButton(
                    icon: Icon(s.playing ? Icons.pause : Icons.play_arrow),
                    onPressed: c.togglePlay,
                  ),
                IconButton(icon: const Icon(Icons.skip_next), onPressed: c.next),
              ]),
            ),
          ),
        );
      },
    );
  }
}
