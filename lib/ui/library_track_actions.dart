import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../net/connectivity.dart';
import '../source/track.dart';
import 'playlist_picker.dart';
import 'track_actions.dart';
import 'track_tile.dart';

/// TrackTile with like / download / playlist actions and offline greying.
class LibraryTrackActions extends TrackActions {
  const LibraryTrackActions();

  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
    Track track, {
    required VoidCallback onPlay,
    required VoidCallback onEnqueue,
    required bool active,
  }) {
    final repo = ref.watch(libraryRepoProvider);
    final svc = ref.watch(downloadServiceProvider);
    ref.watch(likesProvider); // rebuild on like changes
    ref.watch(downloadsProvider); // rebuild on download changes
    final progress = ref.watch(downloadProgressProvider).value?[track.key];
    final downloaded = repo.isDownloaded(track);
    final online = isOnline(ref);
    final messenger = ScaffoldMessenger.maybeOf(context);
    return TrackTile(
      track,
      active: active,
      enabled: online || downloaded,
      onPlay: onPlay,
      onEnqueue: onEnqueue,
      liked: repo.isLiked(track),
      onLike: () => repo.toggleLike(track),
      downloaded: downloaded,
      progress: progress,
      localArt: repo.localArtFor(track),
      onDownload: online
          ? () => svc.download(track).catchError(
              (Object _) => messenger?.showSnackBar(const SnackBar(content: Text(S.sourceUnavailable))))
          : null,
      onDelete: () => svc.delete(track),
      onAddToPlaylist: () => showPlaylistPicker(context, ref, track),
    );
  }
}
