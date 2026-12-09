import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import '../source/dash_hls.dart';
import '../source/music_source.dart';
import '../source/stream_cache.dart';
import '../source/track.dart';
import 'audio_handler.dart';
import 'just_audio_backend.dart';
import 'player_controller.dart';

/// Overridden in main() with the real, initialized controller.
final playerControllerProvider = Provider<PlayerController>(
  (ref) => throw UnimplementedError('playerControllerProvider not initialized'),
);

/// Creates audio engine, audio session and (on iOS) the system media
/// session. Call once at startup.
Future<PlayerController> setupPlayer({
  required MusicSource source,
  required StreamCache cache,
  String? Function(Track)? localPathFor,
  void Function(Track)? onTrackStarted,
}) async {
  if (Platform.isWindows) JustAudioMediaKit.ensureInitialized(windows: true);

  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());

  final backend = JustAudioBackend();
  // AVPlayer cannot seek (and misreads the duration) in YouTube's fragmented
  // MP4: on iOS play streams and downloads as HLS byte ranges instead.
  // media_kit on Windows handles them as they are.
  final hls = Platform.isIOS ? HlsAdapter(getRange: _getRange) : null;
  final controller = PlayerController(
    backend: backend,
    source: source,
    cache: cache,
    localPathFor: localPathFor,
    onTrackStarted: onTrackStarted,
    playableUrl: hls?.playable,
    playableFile: hls?.playableFile,
  );

  session.interruptionEventStream.listen((e) {
    if (e.type == AudioInterruptionType.duck) return; // keep playing quieter
    controller.onInterruption(
      begin: e.begin,
      shouldResume: e.type == AudioInterruptionType.pause,
    );
  });
  session.becomingNoisyEventStream.listen((_) => controller.pause());

  if (Platform.isIOS || Platform.isAndroid || Platform.isMacOS) {
    await AudioService.init(
      builder: () => MusiqiAudioHandler(controller, backend.player),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'az.musiqiapp.player.audio',
        androidNotificationChannelName: 'MusiqiApp',
        androidStopForegroundOnPause: true,
      ),
    );
  }
  return controller;
}

Future<Uint8List> _getRange(Uri url, int from, int to) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(url);
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-$to');
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != HttpStatus.partialContent && res.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${res.statusCode}', uri: url);
    }
    final b = BytesBuilder(copy: false);
    await for (final chunk in res.timeout(const Duration(seconds: 10))) {
      b.add(chunk);
    }
    return b.takeBytes();
  } finally {
    client.close(force: true);
  }
}
