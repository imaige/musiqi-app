import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../player/player_setup.dart';
import '../player/queue_state.dart';
import '../source/track.dart';
import 'track_tile.dart';

/// TrackTile wired to the player (and, when available, library/downloads
/// via [trackActionsProvider]).
class TrackRow extends ConsumerWidget {
  const TrackRow({super.key, required this.track, required this.onPlay});

  final Track track;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(playerControllerProvider);
    final actions = ref.watch(trackActionsProvider);
    return StreamBuilder<QueueState>(
      stream: controller.state,
      initialData: controller.value,
      builder: (context, snap) => actions.build(
        context,
        ref,
        track,
        onPlay: onPlay,
        active: snap.data?.current == track,
        onEnqueue: () {
          controller.enqueue(track);
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(const SnackBar(content: Text(S.addedToQueue)));
        },
      ),
    );
  }
}

/// Builds a TrackTile. Base version: play + enqueue only. Library task
/// overrides it with like/download/playlist actions.
class TrackActions {
  const TrackActions();

  Widget build(
    BuildContext context,
    WidgetRef ref,
    Track track, {
    required VoidCallback onPlay,
    required VoidCallback onEnqueue,
    required bool active,
  }) =>
      TrackTile(track, onPlay: onPlay, onEnqueue: onEnqueue, active: active);

  /// Extra controls under the player buttons. None without the library.
  Widget playerExtras(BuildContext context, WidgetRef ref, Track track) => const SizedBox.shrink();
}

final trackActionsProvider = Provider<TrackActions>((ref) => const TrackActions());
