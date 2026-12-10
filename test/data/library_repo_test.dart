import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/data/db.dart';
import 'package:musiqi_app/data/library_repo.dart';

import '../helpers/fakes.dart';

void main() {
  late AppDb db;
  late LibraryRepo repo;

  setUp(() async {
    db = AppDb(NativeDatabase.memory());
    repo = await LibraryRepo.open(db);
  });
  tearDown(() => db.close());

  test('like_unlike', () async {
    await repo.like(t('1'));
    await repo.like(t('2'));
    expect((await repo.watchLikes().first).map((e) => e.id), ['2', '1']); // newest first
    expect(repo.isLiked(t('1')), isTrue);
    await repo.unlike(t('1').key);
    expect((await repo.watchLikes().first).map((e) => e.id), ['2']);
    expect(repo.isLiked(t('1')), isFalse);
  });

  test('playlist_crud_and_order', () async {
    final id = await repo.createPlaylist('Yol');
    await repo.addToPlaylist(id, t('1'));
    await repo.addToPlaylist(id, t('2'));
    await repo.addToPlaylist(id, t('1')); // duplicate ignored
    expect((await repo.watchPlaylist(id).first).map((e) => e.id), ['1', '2']);
    final pls = await repo.watchPlaylists().first;
    expect(pls.single.name, 'Yol');
    expect(pls.single.count, 2);
    await repo.removeFromPlaylist(id, t('1').key);
    expect((await repo.watchPlaylist(id).first).map((e) => e.id), ['2']);
    await repo.deletePlaylist(id);
    expect(await repo.watchPlaylists().first, isEmpty);
  });

  test('history_capped_200_newest_first_no_consecutive_dupes', () async {
    for (var i = 0; i < 205; i++) {
      await repo.addHistory(t('$i'));
    }
    await repo.addHistory(t('204')); // same as last: not added twice
    final h = await repo.watchHistory().first;
    expect(h, hasLength(200));
    expect(h.first.id, '204');
  });

  test('most_played_by_count_then_recent', () async {
    for (final id in ['1', '2', '1', '3', '1', '2', '4']) {
      await repo.addHistory(t(id));
    }
    final top = await repo.watchMostPlayed(limit: 3).first;
    expect(top.map((e) => e.id), ['1', '2', '4'], reason: '4 and 3 tie at 1 play, 4 is newer');
  });

  test('downloads_index', () async {
    expect(repo.localPathFor(t('1')), isNull);
    await repo.markDownloaded(t('1'), 'C:/m/yt_1.m4a', 'C:/a/yt_1.jpg');
    expect(repo.localPathFor(t('1')), 'C:/m/yt_1.m4a');
    expect(repo.localArtFor(t('1')), 'C:/a/yt_1.jpg');
    expect((await repo.watchDownloads().first).single.id, '1');
    // survives reopen
    final repo2 = await LibraryRepo.open(db);
    expect(repo2.localPathFor(t('1')), 'C:/m/yt_1.m4a');
    await repo.unmarkDownloaded(t('1'));
    expect(repo.localPathFor(t('1')), isNull);
    expect(await repo.watchDownloads().first, isEmpty);
  });

  test('track_metadata_roundtrip', () async {
    final tr = t('9');
    await repo.like(tr);
    final got = (await repo.watchLikes().first).single;
    expect(got.title, tr.title);
    expect(got.artist, tr.artist);
  });

  test('paths_survive_container_move', () async {
    // iOS moves the app container on update: stored paths must be relative.
    final r1 = await LibraryRepo.open(db, basePath: '/old/Documents');
    await r1.markDownloaded(t('1'), '/old/Documents/music/yt_1.m4a', '/old/Documents/art/yt_1.jpg');
    final r2 = await LibraryRepo.open(db, basePath: '/new/Documents');
    expect(r2.localPathFor(t('1')), '/new/Documents/music/yt_1.m4a');
    expect(r2.localArtFor(t('1')), '/new/Documents/art/yt_1.jpg');
  });
}
