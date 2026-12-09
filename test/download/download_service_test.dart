import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/data/db.dart';
import 'package:musiqi_app/data/library_repo.dart';
import 'package:musiqi_app/download/download_service.dart';

import '../helpers/fakes.dart';

class FakeFetcher implements FileFetcher {
  bool failAudio = false;
  int audioCalls = 0;
  final events = <String>[];
  @override
  Future<void> fetch(Uri url, File dest, {int? size, void Function(double)? onProgress}) async {
    final isArt = url.path.endsWith('.jpg') || url.host == 'img';
    if (!isArt) {
      audioCalls++;
      events.add('fetch');
    }
    await dest.writeAsBytes([1, 2, 3]);
    onProgress?.call(0.5);
    if (!isArt && failAudio) throw const SocketException('lost');
  }
}

void main() {
  late Directory dir;
  late AppDb db;
  late LibraryRepo repo;
  late FakeFetcher fetcher;
  late FakeSource source;
  late DownloadService svc;
  final released = <String>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('musiqi');
    db = AppDb(NativeDatabase.memory());
    repo = await LibraryRepo.open(db);
    fetcher = FakeFetcher();
    source = FakeSource();
    released.clear();
    svc = DownloadService(
      repo: repo,
      source: source,
      fetcher: fetcher,
      baseDir: () async => dir,
      beforeDelete: (t) async => released.add(t.id),
      delay: (d) async => fetcher.events.add('wait:${d.inSeconds}'),
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('download_waits_for_ad_time', () async {
    source.wait = const Duration(seconds: 6);
    await svc.download(t('1'));
    expect(fetcher.events.first, startsWith('wait:'));
    expect(fetcher.events.last, 'fetch');
  });

  test('download_writes_file_and_marks', () async {
    await svc.download(t('1'));
    final p = repo.localPathFor(t('1'))!;
    expect(File(p).existsSync(), isTrue);
    expect(p, endsWith('yt_1.m4a'));
    expect(File('$p.part').existsSync(), isFalse);
  });

  test('interrupted_download_not_marked', () async {
    fetcher.failAudio = true;
    await expectLater(svc.download(t('1')), throwsA(isA<SocketException>()));
    expect(repo.localPathFor(t('1')), isNull);
    final leftovers = dir.listSync(recursive: true).where((e) => e.path.endsWith('.part'));
    expect(leftovers, isEmpty);
    fetcher.failAudio = false;
    await svc.download(t('1'));
    expect(repo.localPathFor(t('1')), isNotNull);
  });

  test('duplicate_download_ignored', () async {
    await Future.wait([svc.download(t('1')), svc.download(t('1'))]);
    expect(fetcher.audioCalls, 1);
    await svc.download(t('1')); // already downloaded
    expect(fetcher.audioCalls, 1);
  });

  test('delete_while_playing', () async {
    await svc.download(t('1'));
    final p = repo.localPathFor(t('1'))!;
    await svc.delete(t('1'));
    expect(released, ['1']);
    expect(File(p).existsSync(), isFalse);
    expect(repo.localPathFor(t('1')), isNull);
  });

  test('download_all_downloads_each', () async {
    await svc.downloadAll([t('1'), t('2'), t('3')]);
    expect(repo.localPathFor(t('3')), isNotNull);
    expect(fetcher.audioCalls, 3);
  });

  test('progress_reported', () async {
    final seen = <Map<String, double>>[];
    final sub = svc.progress.listen(seen.add);
    await svc.download(t('1'));
    await Future<void>.delayed(Duration.zero);
    expect(seen.any((m) => m[t('1').key] == 0.5), isTrue);
    expect(seen.last.containsKey(t('1').key), isFalse);
    await sub.cancel();
  });
}
