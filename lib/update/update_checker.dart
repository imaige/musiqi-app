import 'dart:io';

import 'package:dio/dio.dart';

const repoSlug = 'imaige/musiqi-app';

class UpdateInfo {
  const UpdateInfo(this.version, this.installerUrl);
  final String version;
  final Uri installerUrl;
}

int compareVersions(String a, String b) {
  List<int> parts(String v) => v.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// Checks GitHub Releases for a newer Windows installer.
class UpdateChecker {
  UpdateChecker({required this.fetchLatest});

  factory UpdateChecker.github([Dio? dio]) {
    final d = dio ?? Dio();
    return UpdateChecker(fetchLatest: () async {
      final r = await d.get<Map<String, dynamic>>(
          'https://api.github.com/repos/$repoSlug/releases/latest',
          options: Options(headers: {'Accept': 'application/vnd.github+json'}));
      return r.data ?? {};
    });
  }

  final Future<Map<String, dynamic>> Function() fetchLatest;

  Future<UpdateInfo?> check(String currentVersion) async {
    try {
      final r = await fetchLatest();
      final tag = (r['tag_name'] as String? ?? '').replaceFirst('v', '');
      if (tag.isEmpty || compareVersions(tag, currentVersion) <= 0) return null;
      final assets = (r['assets'] as List? ?? const []).cast<Map>();
      final exe = assets.where((a) => a['name'] == 'MusiqiApp-Setup.exe').firstOrNull;
      if (exe == null) return null;
      return UpdateInfo(tag, Uri.parse(exe['browser_download_url'] as String));
    } catch (_) {
      return null;
    }
  }
}

/// Downloads the installer to temp and starts it (Windows only).
Future<void> runInstaller(UpdateInfo u, {Dio? dio}) async {
  final path = '${Directory.systemTemp.path}\\MusiqiApp-Setup-${u.version}.exe';
  await (dio ?? Dio()).downloadUri(u.installerUrl, path);
  await Process.start(path, ['/SILENT'], mode: ProcessStartMode.detached);
  exit(0);
}
