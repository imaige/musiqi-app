import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/ui/library_screen.dart';
import 'package:musiqi_app/ui/playlist_screen.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('likes_tab_lists_and_plays', (tester) async {
    final h = Harness();
    await tester.runAsync(() async {
      await h.withLibrary();
      await h.repo!.like(t('1'));
      await h.repo!.like(t('2'));
    });
    await h.pump(tester, const Scaffold(body: LibraryScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('T2'), findsOneWidget);
    await tester.tap(find.text('T1'));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('1'));
    await tester.runAsync(h.dispose);
  });

  testWidgets('create_playlist_from_library', (tester) async {
    final h = Harness();
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const Scaffold(body: LibraryScreen()));
    await tester.tap(find.text(S.playlists));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.newPlaylist));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Yol');
    await tester.tap(find.text(S.create));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Yol'), findsOneWidget);
    await tester.runAsync(h.dispose);
  });

  testWidgets('playlist_download_all', (tester) async {
    final h = Harness();
    late int id;
    await tester.runAsync(() async {
      await h.withLibrary();
      id = await h.repo!.createPlaylist('Yol');
      await h.repo!.addToPlaylist(id, t('1'));
      await h.repo!.addToPlaylist(id, t('2'));
    });
    await h.pump(tester, PlaylistScreen(id: id, name: 'Yol'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.downloadAll));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(h.repo!.isDownloaded(t('1')), isTrue);
    expect(h.repo!.isDownloaded(t('2')), isTrue);
    await tester.runAsync(h.dispose);
  });
}
