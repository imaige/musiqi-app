import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'update_checker.dart';

/// Newer Windows installer, or null. iOS updates come through SideStore.
final updateInfoProvider = FutureProvider<UpdateInfo?>((ref) async {
  if (!Platform.isWindows) return null;
  final info = await PackageInfo.fromPlatform();
  return UpdateChecker.github().check(info.version);
});
