import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/net/connectivity.dart';

void main() {
  test('emits_probe_results_on_change_only', () {
    fakeAsync((fa) {
      final answers = [true, true, false, false, true];
      var i = 0;
      final seen = <bool>[];
      onlineStream(() async => answers[i++ % answers.length], interval: const Duration(seconds: 10))
          .listen(seen.add);
      fa.flushMicrotasks();
      fa.elapse(const Duration(seconds: 41));
      expect(seen, [true, false, true]);
    });
  });

  test('probe_exception_counts_as_offline', () {
    fakeAsync((fa) {
      final seen = <bool>[];
      onlineStream(() async => throw Exception('dns'), interval: const Duration(seconds: 10))
          .listen(seen.add);
      fa.flushMicrotasks();
      expect(seen, [false]);
    });
  });
}
