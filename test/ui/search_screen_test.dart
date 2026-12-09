import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/ui/home_shell.dart';
import 'package:musiqi_app/ui/search_screen.dart';
import 'package:musiqi_app/ui/home_screen.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('search_shows_results_and_tap_plays', (tester) async {
    final h = Harness(results: [t('1'), t('2')]);
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const HomeShell());
    await tester.tap(find.text(S.navSearch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Miri');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(h.source.queries, ['Miri']);
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('T2'), findsOneWidget);
    await tester.tap(find.text('T2'));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('2'));
    // mini player shows current track
    expect(find.byKey(const Key('mini-title')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('mini-title'))).data, 'T2');
    await tester.runAsync(h.dispose);
  });

  testWidgets('search_zero_results_message', (tester) async {
    final h = Harness();
    await h.pump(tester, const Scaffold(body: SearchScreen()));
    await tester.enterText(find.byType(TextField), 'yoxdur');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text(S.noResults), findsOneWidget);
  });

  testWidgets('search_empty_query_no_request', (tester) async {
    final h = Harness(results: [t('1')]);
    await h.pump(tester, const Scaffold(body: SearchScreen()));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(h.source.queries, isEmpty);
  });

  testWidgets('search_shows_recent_when_query_empty', (tester) async {
    final h = Harness();
    await tester.runAsync(() async {
      await h.withLibrary();
      await h.repo!.addHistory(t('1'));
      await h.repo!.addHistory(t('2'));
      await h.repo!.addHistory(t('1'));
    });
    await h.pump(tester, const Scaffold(body: SearchScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text(S.recent), findsOneWidget);
    expect(find.text('T1'), findsOneWidget, reason: 'no duplicates');
    expect(find.text('T2'), findsOneWidget);
    await tester.tap(find.text('T2'));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('2'));
    await tester.runAsync(h.dispose);
  });

  test('recent_tracks_distinct_newest_first_capped', () {
    final hist = [t('3'), t('1'), t('3'), for (var i = 10; i < 30; i++) t('$i')];
    final r = recentTracks(hist);
    expect(r, hasLength(10));
    expect(r.take(3).map((e) => e.id), ['3', '1', '10']);
  });
}
