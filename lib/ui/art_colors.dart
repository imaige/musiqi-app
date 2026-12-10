import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../library/providers.dart';
import '../source/track.dart';

/// Dark color scheme taken from the song's cover (downloaded art first).
/// Null when there is no cover or it cannot be read.
final artColorsProvider = FutureProvider.family<ColorScheme?, Track>((ref, t) async {
  ImageProvider? img;
  try {
    final local = ref.read(libraryRepoProvider).localArtFor(t);
    if (local != null && File(local).existsSync()) img = FileImage(File(local));
  } catch (_) {
    // no library (tests) or no download
  }
  if (img == null && t.thumbUrl.isNotEmpty) img = CachedNetworkImageProvider(t.thumbUrl);
  if (img == null) return null;
  try {
    return await ColorScheme.fromImageProvider(provider: img, brightness: Brightness.dark)
        .timeout(const Duration(seconds: 8));
  } catch (_) {
    return null;
  }
});
