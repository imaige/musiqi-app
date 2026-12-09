import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../net/connectivity.dart';
import '../player/player_setup.dart';
import '../source/track.dart';
import 'track_actions.dart';

/// Plays [tracks] from [index]. Offline, only downloaded tracks are queued;
/// tapping a non-downloaded one does nothing.
void playFrom(WidgetRef ref, List<Track> tracks, int index) {
  final controller = ref.read(playerControllerProvider);
  if (isOnline(ref)) {
    controller.playTracks(tracks, start: index);
    return;
  }
  final repo = ref.read(libraryRepoProvider);
  if (!repo.isDownloaded(tracks[index])) return;
  final playable = tracks.where(repo.isDownloaded).toList();
  controller.playTracks(playable, start: playable.indexOf(tracks[index]));
}

class TrackListView extends ConsumerWidget {
  const TrackListView(this.tracks, {super.key, this.emptyText = S.empty, this.header});

  final List<Track> tracks;
  final String emptyText;
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty && header == null) return Center(child: Text(emptyText));
    final offset = header == null ? 0 : 1;
    return ListView.builder(
      itemCount: tracks.length + offset,
      itemBuilder: (_, i) {
        if (i < offset) return header!;
        final idx = i - offset;
        return TrackRow(track: tracks[idx], onPlay: () => playFrom(ref, tracks, idx));
      },
    );
  }
}
