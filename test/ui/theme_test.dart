import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musiqi_app/ui/theme.dart';

void main() {
  test('theme_is_pure_black', () {
    final t = appTheme();
    expect(t.scaffoldBackgroundColor, Colors.black);
    expect(t.colorScheme.surface, Colors.black);
    expect(t.brightness, Brightness.dark);
  });
}
