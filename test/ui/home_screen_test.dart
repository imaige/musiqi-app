import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/ui/home_screen.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  test('greeting_by_hour', () {
    expect(greetingFor(DateTime(2026, 1, 1, 8)), S.goodMorning);
    expect(greetingFor(DateTime(2026, 1, 1, 14)), S.goodAfternoon);
    expect(greetingFor(DateTime(2026, 1, 1, 20)), S.goodEvening);
    expect(greetingFor(DateTime(2026, 1, 1, 2)), S.goodNight);
  });

  testWidgets('home_shows_recent_top_and_liked_rows', (tester) async {
    final h = Harness();
    await tester.runAsync(() async {
      await h.withLibrary();
      for (final id in ['1', '2', '1', '3']) {
        await h.repo!.addHistory(t(id));
      }
      await h.repo!.like(t('9'));
    });
    await h.pump(tester, const Scaffold(body: HomeScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text(S.recent), findsOneWidget);
    expect(find.text(S.mostPlayed), findsOneWidget);
    expect(find.text(S.likes), findsOneWidget);
    final recent = find.byKey(const Key('home-recent'));
    expect(find.descendant(of: recent, matching: find.text('T3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home-top')), matching: find.text('T1')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home-liked')), matching: find.text('T9')),
        findsOneWidget);
    await tester.tap(find.descendant(of: recent, matching: find.text('T1')));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('1'));
    expect(h.controller.queue.map((e) => e.id), ['3', '1', '2'], reason: 'plays the row as a list');
    await tester.runAsync(h.dispose);
  });

  testWidgets('home_empty_hint_and_no_library', (tester) async {
    final h = Harness();
    await h.pump(tester, const Scaffold(body: HomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text(S.homeEmpty), findsOneWidget);
    expect(find.byKey(const Key('home-greeting')), findsOneWidget);
  });
}
