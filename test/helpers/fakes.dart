import 'dart:async';

import 'package:musiqi_app/player/audio_backend.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/track.dart';

Track t(String id) => Track(id: id, source: 'yt', title: 'T$id', artist: 'A$id');

class FakeBackend implements AudioBackend {
  final log = <String>[];
  Duration pos = Duration.zero;
  bool isPlaying = false;
  final _completed = StreamController<void>.broadcast();
  final _errors = StreamController<Object>.broadcast();
  @override
  Stream<void> get completed => _completed.stream;
  @override
  Stream<Object> get errors => _errors.stream;
  @override
  Duration get position => pos;
  @override
  Stream<Duration> get positionStream => Stream.value(pos);
  @override
  Duration? get duration => const Duration(minutes: 3);
  @override
  bool get playing => isPlaying;
  @override
  Future<void> setUrl(Uri url) async => log.add('url:$url');
  @override
  Future<void> setFile(String path) async => log.add('file:$path');
  @override
  Future<void> play() async {
    isPlaying = true;
    log.add('play');
  }
  @override
  Future<void> pause() async {
    isPlaying = false;
    log.add('pause');
  }
  @override
  Future<void> seek(Duration d) async {
    pos = d;
    log.add('seek:${d.inSeconds}');
  }
  @override
  Future<void> stop() async {
    isPlaying = false;
    log.add('stop');
  }
  void complete() => _completed.add(null);
  void fail(Object e) => _errors.add(e);
}

class FakeSource implements MusicSource {
  FakeSource({this.results = const []});
  List<Track> results;
  final queries = <String>[];
  int resolves = 0;
  final resolvedIds = <String>[];
  Duration life = const Duration(hours: 1);
  Duration wait = Duration.zero; // ad wait before the URL works
  Completer<void>? gate; // when set, resolve waits for it
  DateTime Function() now = DateTime.now;
  @override
  Future<List<Track>> search(String query) async {
    queries.add(query);
    return results;
  }

  /// Tracks returned by [related] (autoplay), per seed id.
  Map<String, List<Track>> relatedFor = {};
  final relatedIds = <String>[];
  @override
  Future<List<Track>> related(String id) async {
    relatedIds.add(id);
    return relatedFor[id] ?? const [];
  }

  @override
  Future<ResolvedStream> resolveStream(String id) async {
    resolves++;
    resolvedIds.add(id);
    final n = resolves;
    if (gate != null) await gate!.future;
    return ResolvedStream(
        url: Uri.parse('https://s/$id/$n'),
        mimeType: 'audio/mp4',
        expiresAt: now().add(life),
        availableAt: wait == Duration.zero ? null : now().add(wait));
  }
}

