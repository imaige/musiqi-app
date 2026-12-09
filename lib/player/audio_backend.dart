/// Minimal audio engine interface so the controller is testable.
abstract class AudioBackend {
  Future<void> setUrl(Uri url);
  Future<void> setFile(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration d);
  Future<void> stop();
  Duration get position;
  Stream<Duration> get positionStream;
  Duration? get duration;
  bool get playing;

  /// Fires when the current track ends.
  Stream<void> get completed;

  /// Playback errors (network, decoding).
  Stream<Object> get errors;
}
