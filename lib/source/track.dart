/// A song from any [MusicSource]. Identity is `source + id`.
class Track {
  const Track({
    required this.id,
    required this.source,
    required this.title,
    required this.artist,
    this.duration,
    this.thumbUrl = '',
  });

  final String id;
  final String source;
  final String title;
  final String artist;
  final Duration? duration;
  final String thumbUrl;

  /// Stable key used by DB and file names.
  String get key => '${source}_$id';

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'title': title,
        'artist': artist,
        'durationMs': duration?.inMilliseconds,
        'thumbUrl': thumbUrl,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        source: j['source'] as String,
        title: j['title'] as String,
        artist: j['artist'] as String,
        duration: j['durationMs'] == null ? null : Duration(milliseconds: j['durationMs'] as int),
        thumbUrl: (j['thumbUrl'] as String?) ?? '',
      );

  @override
  bool operator ==(Object other) => other is Track && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
