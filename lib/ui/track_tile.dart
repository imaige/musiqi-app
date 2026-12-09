import 'package:material_ui/material_ui.dart';

import '../source/track.dart';
import 'theme.dart';
import 'track_art.dart';

/// One song row. Actions not provided are hidden.
class TrackTile extends StatelessWidget {
  const TrackTile(
    this.track, {
    super.key,
    this.onPlay,
    this.onEnqueue,
    this.onDownload,
    this.onLike,
    this.onAddToPlaylist,
    this.onDelete,
    this.liked = false,
    this.downloaded = false,
    this.progress,
    this.enabled = true,
    this.localArt,
    this.active = false,
  });

  final Track track;
  final VoidCallback? onPlay;
  final VoidCallback? onEnqueue;
  final VoidCallback? onDownload;
  final VoidCallback? onLike;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onDelete;
  final bool liked;
  final bool downloaded;
  final double? progress; // 0..1 while downloading
  final bool enabled;
  final String? localArt;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? Theme.of(context).colorScheme.primary : null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: ListTile(
        onTap: enabled ? onPlay : null,
        leading: TrackArt(track, localPath: localArt),
        title: Text(track.title,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color)),
        subtitle: Text(
          [track.artist, formatDuration(track.duration)].where((e) => e.isNotEmpty).join(' • '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (progress != null)
            SizedBox(
                width: 20, height: 20, child: CircularProgressIndicator(value: progress, strokeWidth: 2))
          else if (downloaded)
            const Icon(Icons.download_done, size: 18),
          if (onLike != null)
            IconButton(
              icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
              onPressed: onLike,
            ),
          _menu(context),
        ]),
      ),
    );
  }

  Widget _menu(BuildContext context) {
    final items = <(String, IconData, VoidCallback)>[
      if (onEnqueue != null) ('Novbeye elave et', Icons.queue_music, onEnqueue!),
      if (onAddToPlaylist != null) ('Playliste elave et', Icons.playlist_add, onAddToPlaylist!),
      if (onDownload != null && !downloaded && progress == null) ('Yukle', Icons.download, onDownload!),
      if (onDelete != null && downloaded) ('Yuklemeni sil', Icons.delete_outline, onDelete!),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<int>(
      icon: const Icon(Icons.more_vert),
      onSelected: (i) => items[i].$3(),
      itemBuilder: (_) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem(value: i, child: ListTile(leading: Icon(items[i].$2), title: Text(items[i].$1))),
      ],
    );
  }
}
