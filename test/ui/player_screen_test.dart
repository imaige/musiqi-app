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

  testWidgets('player_download_button_downloads_current', (tester) async {
    final h = Harness();
    await tester.runAsync(h.withLibrary);
    await h.controller.playTracks([t('1')]);
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('player-download')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(h.repo!.isDownloaded(t('1')), isTrue);
    expect(find.byKey(const Key('player-downloaded')), findsOneWidget);
    await tester.runAsync(h.dispose);
  });

  testWidgets('player_without_library_has_no_download_button', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('player-download')), findsNothing);
  });
}
