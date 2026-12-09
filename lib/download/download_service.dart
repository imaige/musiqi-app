import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import '../data/library_repo.dart';
import '../source/music_source.dart';
import '../source/track.dart';

/// Writes a URL to a file. Real impl downloads in Range chunks.
abstract class FileFetcher {
  Future<void> fetch(Uri url, File dest, {int? size, void Function(double)? onProgress});
}

/// Downloads songs (+ cover) to `<base>/music` and `<base>/art`.
/// Files are written as `.part` and renamed only on success.
class DownloadService {
  DownloadService({
    required this.repo,
    required this.source,
    required this.fetcher,
    required this.baseDir,
    this.beforeDelete,
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? Future<void>.delayed;

  final Future<void> Function(Duration) _delay;

  final LibraryRepo repo;
  final MusicSource source;
  final FileFetcher fetcher;
  final Future<Directory> Function() baseDir;

  /// Called before a file is removed (player releases the file).
  final Future<void> Function(Track)? beforeDelete;

  final _inFlight = <String, Future<void>>{};
  final _progress = <String, double>{};
  final _progressCtl = StreamController<Map<String, double>>.broadcast();

  Stream<Map<String, double>> get progress => _progressCtl.stream;
  Map<String, double> get currentProgress => Map.unmodifiable(_progress);

  void _setProgress(String key, double? v) {
    if (v == null) {
      _progress.remove(key);
    } else {
      _progress[key] = v;
    }
    _progressCtl.add(Map.unmodifiable(_progress));
  }

  Future<void> download(Track t) {
    if (repo.isDownloaded(t)) return Future.value();
    // Block body: returning the removed Future from whenComplete would make
    // the future wait on itself.
    return _inFlight[t.key] ??= _download(t).whenComplete(() {
      _inFlight.remove(t.key);
    });
  }

  Future<void> downloadAll(List<Track> tracks, {int parallel = 2}) async {
    final queue = [...tracks.where((t) => !repo.isDownloaded(t))];
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final t = queue.removeAt(0);
        try {
          await download(t);
        } catch (_) {
          // one failed song must not stop the rest
        }
      }
    }

    await Future.wait(List.generate(parallel, (_) => worker()));
  }

  Future<void> _download(Track t) async {
    final base = await baseDir();
    final music = Directory('${base.path}/music')..createSync(recursive: true);
    final artDir = Directory('${base.path}/art')..createSync(recursive: true);
    final dest = File('${music.path}/${t.key}.m4a');
    final part = File('${dest.path}.part');
    _setProgress(t.key, 0);
    try {
      final rs = await source.resolveStream(t.id).timeout(const Duration(seconds: 30));
      final wait = rs.availableAt?.difference(DateTime.now());
      if (wait != null && wait > Duration.zero) await _delay(wait);
      await fetcher.fetch(rs.url, part,
          size: rs.sizeBytes, onProgress: (p) => _setProgress(t.key, p));
      if (dest.existsSync()) dest.deleteSync();
      await part.rename(dest.path);

      String? artPath;
      if (t.thumbUrl.isNotEmpty) {
        final art = File('${artDir.path}/${t.key}.jpg');
        try {
          await fetcher.fetch(Uri.parse(t.thumbUrl), art);
          artPath = art.path;
        } catch (_) {
          artPath = null; // cover is optional
        }
      }
      await repo.markDownloaded(t, dest.path, artPath);
    } catch (_) {
      if (part.existsSync()) part.deleteSync();
      rethrow;
    } finally {
      _setProgress(t.key, null);
    }
  }

  Future<void> delete(Track t) async {
    await beforeDelete?.call(t);
    final path = repo.localPathFor(t);
    final art = repo.localArtFor(t);
    await repo.unmarkDownloaded(t);
    for (final p in [path, art]) {
      if (p == null) continue;
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    }
  }
}

/// Real fetcher: dio, 4 MB Range chunks (YouTube throttles single big
/// requests), appends to the file.
class DioFileFetcher implements FileFetcher {
  DioFileFetcher(this.dio);
  final Dio dio;
  static const chunk = 4 * 1024 * 1024;

  @override
  Future<void> fetch(Uri url, File dest, {int? size, void Function(double)? onProgress}) async {
    if (size == null) {
      await dio.downloadUri(url, dest.path,
          onReceiveProgress: (r, total) => total > 0 ? onProgress?.call(r / total) : null);
      return;
    }
    final sink = dest.openWrite();
    try {
      var start = 0;
      while (start < size) {
        final end = (start + chunk - 1).clamp(0, size - 1);
        final res = await dio.getUri<ResponseBody>(url,
            options: Options(
              responseType: ResponseType.stream,
              headers: {'Range': 'bytes=$start-$end'},
            ));
        await for (final data in res.data!.stream) {
          sink.add(data);
          start += data.length;
          onProgress?.call(start / size);
        }
      }
    } finally {
      await sink.close();
    }
  }
}
