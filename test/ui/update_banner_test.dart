import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/l10n/strings.dart';
import 'package:musiqi_app/ui/home_shell.dart';
import 'package:musiqi_app/update/update_checker.dart';

import '../helpers/app_harness.dart';

void main() {
  testWidgets('update_banner_shown_when_available', (tester) async {
    final h = Harness(update: UpdateInfo('1.0.9', Uri.parse('https://x/s.exe')));
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const HomeShell());
    await tester.pumpAndSettle();
    expect(find.text('${S.updateAvailable}: 1.0.9'), findsOneWidget);
    expect(find.text(S.update), findsOneWidget);
    await tester.runAsync(h.dispose);
  });

  testWidgets('no_banner_without_update', (tester) async {
    final h = Harness();
    await tester.runAsync(h.withLibrary);
    await h.pump(tester, const HomeShell());
    await tester.pumpAndSettle();
    expect(find.text(S.update), findsNothing);
    await tester.runAsync(h.dispose);
  });
}
