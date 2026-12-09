import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/main.dart';

import 'helpers/app_harness.dart';

void main() {
  testWidgets('app_shows_navigation', (tester) async {
    final h = Harness();
    await tester.runAsync(h.withLibrary);
    await tester.pumpWidget(ProviderScope(overrides: h.overrides, child: const MusiqiApp()));
    expect(find.text(S.navSearch), findsWidgets);
    expect(find.text(S.navLibrary), findsWidgets);
    await tester.runAsync(h.dispose);
  });
}
