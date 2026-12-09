import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../source/track.dart';

/// Cover image: local file first (offline), then network, else an icon.
class TrackArt extends StatelessWidget {
  const TrackArt(this.track, {super.key, this.size = 48, this.localPath, this.radius = 6});

  final Track track;
  final double size;
  final String? localPath;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: Colors.white10,
      child: Icon(Icons.music_note, size: size * 0.5, color: Colors.white38),
    );
    Widget img;
    if (localPath != null && File(localPath!).existsSync()) {
      img = Image.file(File(localPath!), width: size, height: size, fit: BoxFit.cover);
    } else if (track.thumbUrl.isNotEmpty) {
      img = CachedNetworkImage(
        imageUrl: track.thumbUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => placeholder,
        errorWidget: (_, _, _) => placeholder,
      );
    } else {
      img = placeholder;
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
  }
}
