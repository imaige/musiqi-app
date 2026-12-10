import 'track.dart';

/// A playable stream URL with its expiry.
class ResolvedStream {
  const ResolvedStream({
    required this.url,
    required this.mimeType,
    required this.expiresAt,
    this.sizeBytes,
    this.availableAt,
  });

  final Uri url;
  final String mimeType;
  final int? sizeBytes;
  final DateTime expiresAt;

  /// The URL answers 403 before this moment (YouTube makes clients sit
  /// through the pre-roll ad's skip time). Null = usable at once.
  final DateTime? availableAt;
}

/// Thrown when no client of a source can give a playable stream.
class SourceUnavailableException implements Exception {
  const SourceUnavailableException(this.message);
  final String message;
  @override
  String toString() => 'SourceUnavailableException: $message';
}

abstract class MusicSource {
  Future<List<Track>> search(String query);
  Future<ResolvedStream> resolveStream(String id);

  /// Songs similar to [id] for autoplay ("up next" radio), without [id].
  Future<List<Track>> related(String id);
}
