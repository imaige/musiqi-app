import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'db.g.dart';

@DataClassName('TrackRow')
class Tracks extends Table {
  TextColumn get key => text()();
  TextColumn get trackId => text()();
  TextColumn get source => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  IntColumn get durationMs => integer().nullable()();
  TextColumn get thumbUrl => text().withDefault(const Constant(''))();
  TextColumn get localPath => text().nullable()();
  TextColumn get localArt => text().nullable()();
  DateTimeColumn get downloadedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('PlaylistRow')
class Playlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
}

class PlaylistTracks extends Table {
  IntColumn get playlistId => integer().references(Playlists, #id, onDelete: KeyAction.cascade)();
  TextColumn get trackKey => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {playlistId, trackKey};
}

@DataClassName('LikeRow')
class Likes extends Table {
  TextColumn get trackKey => text()();
  DateTimeColumn get likedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {trackKey};
}

@DataClassName('HistoryRow')
class History extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackKey => text()();
  DateTimeColumn get playedAt => dateTime()();
}

@DriftDatabase(tables: [Tracks, Playlists, PlaylistTracks, Likes, History])
class AppDb extends _$AppDb {
  AppDb(super.e);

  factory AppDb.open() => AppDb(driftDatabase(name: 'musiqi'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
      );
}
