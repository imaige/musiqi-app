import 'package:just_audio/just_audio.dart';

import 'audio_backend.dart';

/// [AudioBackend] backed by just_audio (AVPlayer on iOS, libmpv on Windows).
class JustAudioBackend implements AudioBackend {
  JustAudioBackend([AudioPlayer? player]) : player = player ?? AudioPlayer();

  final AudioPlayer player;

  @override
  Stream<void> get completed => player.processingStateStream
      .where((s) => s == ProcessingState.completed)
      .map((_) {});

  @override
  Stream<Object> get errors => player.errorStream;

  @override
  Duration get position => player.position;

  @override
  Stream<Duration> get positionStream => player.positionStream;

  @override
  Duration? get duration => player.duration;

  @override
  bool get playing => player.playing;

  @override
  Future<void> setUrl(Uri url) => player.setAudioSource(AudioSource.uri(url));

  @override
  Future<void> setFile(String path) => player.setAudioSource(AudioSource.file(path));

  // just_audio's play() completes only when playback pauses/stops, so do
  // not await it.
  @override
  Future<void> play() async {
    player.play();
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration d) => player.seek(d);

  @override
  Future<void> stop() => player.stop();
}
