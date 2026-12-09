import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/main.dart';

void main() {
  testWidgets('app_shows_title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MusiqiApp()));
    expect(find.text('MusiqiApp'), findsWidgets);
  });
}
