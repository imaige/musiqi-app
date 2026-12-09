import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'music_source.dart';
import 'stream_cache.dart';

/// Overridden in main() with the real source (needs the JS engine).
final musicSourceProvider = Provider<MusicSource>(
    (ref) => throw UnimplementedError('musicSourceProvider must be overridden'));

final streamCacheProvider = Provider<StreamCache>((ref) => StreamCache());
