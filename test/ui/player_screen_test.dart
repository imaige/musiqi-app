import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/lyrics/lyrics.dart';
import 'package:musiqi_app/player/queue_state.dart';
import 'package:musiqi_app/source/track.dart';
import 'package:musiqi_app/ui/art_colors.dart';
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

  Future<void> openPlayer(WidgetTester tester, Harness h) async {
    await h.pump(
        tester,
        Builder(
            builder: (ctx) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(ctx)
                        .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const PlayerScreen())),
                    child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsOneWidget);
  }

  testWidgets('swipe_down_minimizes_player', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await openPlayer(tester, h);
    await tester.fling(find.text('T1'), const Offset(0, 300), 1200);
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
  });

  testWidgets('small_drag_keeps_player_open', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await openPlayer(tester, h);
    await tester.timedDrag(find.text('T1'), const Offset(0, 40), const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsOneWidget);
  });

  // songs without a duration go straight to /api/search
  LyricsService lyricsFrom(Object? body) =>
      LyricsService(getJson: (u) async => u.path == '/api/get' ? body : [?body]);

  testWidgets('lyrics_follow_position_and_tap_seeks', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    h.backend.pos = const Duration(seconds: 12);
    await h.pump(tester, const PlayerScreen(), extra: [
      lyricsServiceProvider.overrideWithValue(
          lyricsFrom({'syncedLyrics': '[00:05.00]a\n[00:10.00]b\n[00:15.00]c'})),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing, reason: 'cover shown first');
    await tester.tap(find.byKey(const Key('btn-lyrics')));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('lyric-now'))).data, 'b');
    await tester.tap(find.text('c'));
    await tester.pumpAndSettle();
    expect(h.backend.log, contains('seek:15'));
    await tester.tap(find.byKey(const Key('btn-lyrics')));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);
  });

  testWidgets('lyrics_missing_message', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await h.pump(tester, const PlayerScreen(),
        extra: [lyricsServiceProvider.overrideWithValue(lyricsFrom(null))]);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn-lyrics')));
    await tester.pumpAndSettle();
    expect(find.text(S.noLyrics), findsOneWidget);
  });

  testWidgets('no_lyrics_button_without_service', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('btn-lyrics')), findsNothing);
  });

  testWidgets('background_takes_cover_colors', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    final scheme = ColorScheme.fromSeed(seedColor: Colors.green, brightness: Brightness.dark);
    await h.pump(tester, const PlayerScreen(),
        extra: [artColorsProvider.overrideWith((ref, Track tr) async => scheme)]);
    await tester.pumpAndSettle();
    final box = tester.widget<AnimatedContainer>(find.byKey(const Key('player-bg')));
    final g = (box.decoration! as BoxDecoration).gradient! as LinearGradient;
    expect(g.colors.first, scheme.primaryContainer);
    expect(g.colors.last, Colors.black);
  });

  testWidgets('queue_sheet_toggles_autoplay', (tester) async {
    final h = Harness();
    await h.controller.playTracks([t('1')]);
    await h.pump(tester, const PlayerScreen());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.queue_music));
    await tester.pumpAndSettle();
    expect(h.controller.value.autoplay, isTrue);
    await tester.tap(find.byKey(const Key('autoplay-switch')));
    await tester.pumpAndSettle();
    expect(h.controller.value.autoplay, isFalse);
  });
}
