import 'package:drift/drift.dart';

import '../source/track.dart';
import 'db.dart';

class PlaylistInfo {
  const PlaylistInfo(this.id, this.name, this.count);
  final int id;
  final String name;
  final int count;
}

/// Likes, playlists, history and the downloaded-files index.
class LibraryRepo {
  LibraryRepo._(this.db);

  static Future<LibraryRepo> open(AppDb db) async {
    final r = LibraryRepo._(db);
    await r._loadIndex();
    return r;
  }

  final AppDb db;
  final _local = <String, ({String path, String? art})>{};
  final _liked = <String>{};

  static const historyCap = 200;

  Future<void> _loadIndex() async {
    final rows = await (db.select(db.tracks)..where((t) => t.localPath.isNotNull())).get();
    _local
      ..clear()
      ..addEntries(rows.map((r) => MapEntry(r.key, (path: r.localPath!, art: r.localArt))));
    _liked
      ..clear()
      ..addAll((await db.select(db.likes).get()).map((l) => l.trackKey));
  }

  Track _toTrack(TrackRow r) => Track(
        id: r.trackId,
        source: r.source,
        title: r.title,
        artist: r.artist,
        duration: r.durationMs == null ? null : Duration(milliseconds: r.durationMs!),
        thumbUrl: r.thumbUrl,
      );

  Future<void> _upsert(Track t) => db.into(db.tracks).insert(
        TracksCompanion.insert(
          key: t.key,
          trackId: t.id,
          source: t.source,
          title: t.title,
          artist: t.artist,
          durationMs: Value(t.duration?.inMilliseconds),
          thumbUrl: Value(t.thumbUrl),
        ),
        onConflict: DoUpdate((_) => TracksCompanion(
              title: Value(t.title),
              artist: Value(t.artist),
              durationMs: Value(t.duration?.inMilliseconds),
              thumbUrl: Value(t.thumbUrl),
            )),
      );

  // ---- likes
  bool isLiked(Track t) => _liked.contains(t.key);

  Future<void> like(Track t) async {
    await _upsert(t);
    await db.into(db.likes).insertOnConflictUpdate(
        LikesCompanion.insert(trackKey: t.key, likedAt: DateTime.now()));
    _liked.add(t.key);
  }

  Future<void> unlike(String key) async {
    await (db.delete(db.likes)..where((l) => l.trackKey.equals(key))).go();
    _liked.remove(key);
  }

  Future<void> toggleLike(Track t) => isLiked(t) ? unlike(t.key) : like(t);

  Stream<List<Track>> watchLikes() {
    final q = db.select(db.likes).join([innerJoin(db.tracks, db.tracks.key.equalsExp(db.likes.trackKey))])
      ..orderBy([OrderingTerm.desc(db.likes.likedAt), OrderingTerm.desc(db.likes.rowId)]);
    return q.watch().map((rows) => rows.map((r) => _toTrack(r.readTable(db.tracks))).toList());
  }

  // ---- playlists
  Future<int> createPlaylist(String name) =>
      db.into(db.playlists).insert(PlaylistsCompanion.insert(name: name.trim(), createdAt: DateTime.now()));

  Future<void> deletePlaylist(int id) async {
    await (db.delete(db.playlistTracks)..where((p) => p.playlistId.equals(id))).go();
    await (db.delete(db.playlists)..where((p) => p.id.equals(id))).go();
  }

  Future<void> addToPlaylist(int id, Track t) async {
    await _upsert(t);
    final max = db.playlistTracks.position.max();
    final row = await (db.selectOnly(db.playlistTracks)
          ..addColumns([max])
          ..where(db.playlistTracks.playlistId.equals(id)))
        .getSingle();
    final next = (row.read(max) ?? -1) + 1;
    await db.into(db.playlistTracks).insert(
          PlaylistTracksCompanion.insert(playlistId: id, trackKey: t.key, position: next),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> removeFromPlaylist(int id, String key) =>
      (db.delete(db.playlistTracks)..where((p) => p.playlistId.equals(id) & p.trackKey.equals(key))).go();

  Stream<List<PlaylistInfo>> watchPlaylists() {
    final count = db.playlistTracks.trackKey.count();
    final q = db.select(db.playlists).join(
        [leftOuterJoin(db.playlistTracks, db.playlistTracks.playlistId.equalsExp(db.playlists.id))])
      ..addColumns([count])
      ..groupBy([db.playlists.id])
      ..orderBy([OrderingTerm.desc(db.playlists.createdAt)]);
    return q.watch().map((rows) => rows.map((r) {
          final p = r.readTable(db.playlists);
          return PlaylistInfo(p.id, p.name, r.read(count) ?? 0);
        }).toList());
  }

  Stream<List<Track>> watchPlaylist(int id) {
    final q = db.select(db.playlistTracks).join(
        [innerJoin(db.tracks, db.tracks.key.equalsExp(db.playlistTracks.trackKey))])
      ..where(db.playlistTracks.playlistId.equals(id))
      ..orderBy([OrderingTerm.asc(db.playlistTracks.position)]);
    return q.watch().map((rows) => rows.map((r) => _toTrack(r.readTable(db.tracks))).toList());
  }

  // ---- history
  Future<void> addHistory(Track t) async {
    final last = await (db.select(db.history)
          ..orderBy([(h) => OrderingTerm.desc(h.id)])
          ..limit(1))
        .getSingleOrNull();
    if (last?.trackKey == t.key) return;
    await _upsert(t);
    await db.into(db.history).insert(HistoryCompanion.insert(trackKey: t.key, playedAt: DateTime.now()));
    await db.customStatement(
        'DELETE FROM history WHERE id NOT IN (SELECT id FROM history ORDER BY id DESC LIMIT $historyCap)');
  }

  Stream<List<Track>> watchHistory() {
    final q = db.select(db.history).join([innerJoin(db.tracks, db.tracks.key.equalsExp(db.history.trackKey))])
      ..orderBy([OrderingTerm.desc(db.history.id)]);
    return q.watch().map((rows) => rows.map((r) => _toTrack(r.readTable(db.tracks))).toList());
  }

  // ---- downloads
  String? localPathFor(Track t) => _local[t.key]?.path;
  String? localArtFor(Track t) => _local[t.key]?.art;
  bool isDownloaded(Track t) => _local.containsKey(t.key);

  Future<void> markDownloaded(Track t, String path, String? art) async {
    await _upsert(t);
    await (db.update(db.tracks)..where((r) => r.key.equals(t.key))).write(TracksCompanion(
      localPath: Value(path),
      localArt: Value(art),
      downloadedAt: Value(DateTime.now()),
    ));
    _local[t.key] = (path: path, art: art);
  }

  Future<void> unmarkDownloaded(Track t) async {
    await (db.update(db.tracks)..where((r) => r.key.equals(t.key))).write(const TracksCompanion(
      localPath: Value(null),
      localArt: Value(null),
      downloadedAt: Value(null),
    ));
    _local.remove(t.key);
  }

  Stream<List<Track>> watchDownloads() =>
      (db.select(db.tracks)
            ..where((r) => r.localPath.isNotNull())
            ..orderBy([(r) => OrderingTerm.desc(r.downloadedAt)]))
          .watch()
          .map((rows) => rows.map(_toTrack).toList());
}
