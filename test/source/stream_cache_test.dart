import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/stream_cache.dart';

ResolvedStream rs(Duration left) => ResolvedStream(
    url: Uri.parse('https://x'), mimeType: 'audio/mp4', expiresAt: DateTime.now().add(left));

void main() {
  test('valid_entry_returned', () {
    final c = StreamCache()..put('a', rs(const Duration(minutes: 30)));
    expect(c.get('a'), isNotNull);
  });
  test('expired_entry_returns_null', () {
    final c = StreamCache()..put('a', rs(const Duration(minutes: 4)));
    expect(c.get('a'), isNull);
    expect(c.get('missing'), isNull);
  });
}
