import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/ui/home_shell.dart';
import 'package:musiqi_app/ui/library_screen.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('offline_banner_and_search_disabled', (tester) async {
    final h = Harness(online: false);
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const HomeShell());
    await tester.pumpAndSettle();
    expect(find.text(S.offlineBanner), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // search hidden offline
    await tester.runAsync(h.dispose);
  });

  testWidgets('offline_only_downloaded_tracks_play', (tester) async {
    final h = Harness(online: false);
    await tester.runAsync(() async {
      await h.withLibrary();
      await h.repo!.like(t('1'));
      await h.repo!.like(t('2'));
      await h.downloads!.download(t('2'));
    });
    await h.pump(tester, const Scaffold(body: LibraryScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('T1')); // not downloaded: ignored
    await tester.pumpAndSettle();
    expect(h.controller.current, isNull);
    await tester.tap(find.text('T2'));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('2'));
    expect(h.backend.log.first, startsWith('file:'));
    await tester.runAsync(h.dispose);
  });

  testWidgets('online_shows_search', (tester) async {
    final h = Harness();
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const HomeShell());
    await tester.pumpAndSettle();
    expect(find.text(S.offlineBanner), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.runAsync(h.dispose);
  });
}
