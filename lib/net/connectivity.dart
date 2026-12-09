import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// true when any network interface is up.
final onlineProvider = StreamProvider<bool>((ref) async* {
  final c = Connectivity();
  bool on(List<ConnectivityResult> r) => r.any((e) => e != ConnectivityResult.none);
  yield on(await c.checkConnectivity());
  yield* c.onConnectivityChanged.map(on);
});

/// Defaults to online until the first value arrives.
bool isOnline(WidgetRef ref) => ref.watch(onlineProvider).value ?? true;
