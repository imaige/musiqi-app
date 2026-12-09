import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/player/queue_state.dart';
import 'package:musiqi_app/ui/player_screen.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('player_buttons_drive_controller', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1'), t('2')]);
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    expect(find.text('T1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn-play')));
    await tester.pumpAndSettle();
    expect(h.backend.playing, isFalse);
    await tester.tap(find.byKey(const Key('btn-play')));
    await tester.pumpAndSettle();
    expect(h.backend.playing, isTrue);

    await tester.tap(find.byKey(const Key('btn-next')));
    await tester.pumpAndSettle();
    expect(h.controller.current, t('2'));
    expect(find.text('T2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn-repeat')));
    await tester.pumpAndSettle();
    expect(h.controller.value.repeat, PlayRepeat.all);
    await tester.tap(find.byKey(const Key('btn-shuffle')));
    await tester.pumpAndSettle();
    expect(h.controller.value.shuffle, isTrue);
  });

  testWidgets('player_shows_error_text', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    h.backend.fail(Exception('x'));
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('player-error')), findsOneWidget);
  });
}
