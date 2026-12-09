import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'music_source.dart';
import 'stream_cache.dart';
import 'youtube_source.dart';

final musicSourceProvider = Provider<MusicSource>((ref) {
  final s = YoutubeSource.create();
  ref.onDispose(s.close);
  return s;
});

final streamCacheProvider = Provider<StreamCache>((ref) => StreamCache());
