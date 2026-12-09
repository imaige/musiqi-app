import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Real reachability check: DNS lookup of the music host. Catches
/// "Wi-Fi without internet" too. No native plugin needed.
Future<bool> dnsProbe() async {
  final r = await InternetAddress.lookup('music.youtube.com').timeout(const Duration(seconds: 4));
  return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
}

/// Probes now and every [interval]; emits only when the state changes.
/// A throwing probe means offline.
Stream<bool> onlineStream(Future<bool> Function() probe,
    {Duration interval = const Duration(seconds: 10)}) {
  late StreamController<bool> ctl;
  Timer? timer;
  bool? last;
  Future<void> check() async {
    bool on;
    try {
      on = await probe();
    } catch (_) {
      on = false;
    }
    if (on != last && !ctl.isClosed) {
      last = on;
      ctl.add(on);
    }
  }

  ctl = StreamController<bool>(
    onListen: () {
      check();
      timer = Timer.periodic(interval, (_) => check());
    },
    onCancel: () => timer?.cancel(),
  );
  return ctl.stream;
}

/// true when the music host is reachable.
final onlineProvider = StreamProvider<bool>((ref) => onlineStream(dnsProbe));

/// Defaults to online until the first value arrives.
bool isOnline(WidgetRef ref) => ref.watch(onlineProvider).value ?? true;
