import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/update/update_checker.dart';

Map<String, dynamic> release(String tag, {bool exe = true}) => {
      'tag_name': tag,
      'assets': [
        {'name': 'MusiqiApp.ipa', 'browser_download_url': 'https://x/MusiqiApp.ipa'},
        if (exe) {'name': 'MusiqiApp-Setup.exe', 'browser_download_url': 'https://x/MusiqiApp-Setup.exe'},
      ],
    };

void main() {
  test('newer_version_returns_info', () async {
    final c = UpdateChecker(fetchLatest: () async => release('v1.0.7'));
    final u = await c.check('1.0.5');
    expect(u, isNotNull);
    expect(u!.version, '1.0.7');
    expect(u.installerUrl.toString(), 'https://x/MusiqiApp-Setup.exe');
  });

  test('same_or_older_returns_null', () async {
    final c = UpdateChecker(fetchLatest: () async => release('v1.0.7'));
    expect(await c.check('1.0.7'), isNull);
    expect(await c.check('1.0.10'), isNull); // numeric compare, not string
  });

  test('network_error_returns_null', () async {
    final c = UpdateChecker(fetchLatest: () async => throw Exception('offline'));
    expect(await c.check('1.0.1'), isNull);
  });

  test('missing_installer_returns_null', () async {
    final c = UpdateChecker(fetchLatest: () async => release('v1.0.9', exe: false));
    expect(await c.check('1.0.1'), isNull);
  });

  test('compare_versions', () {
    expect(compareVersions('1.0.10', '1.0.9'), greaterThan(0));
    expect(compareVersions('1.0.9', '1.0.9'), 0);
    expect(compareVersions('1.0', '1.0.1'), lessThan(0));
  });
}
