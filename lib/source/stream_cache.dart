import 'music_source.dart';

/// In-memory cache of resolved stream URLs. An entry with less than
/// 5 minutes left is treated as expired.
class StreamCache {
  final _items = <String, ResolvedStream>{};

  ResolvedStream? get(String id) {
    final s = _items[id];
    if (s == null) return null;
    if (s.expiresAt.difference(DateTime.now()) < const Duration(minutes: 5)) {
      _items.remove(id);
      return null;
    }
    return s;
  }

  void put(String id, ResolvedStream s) => _items[id] = s;

  void remove(String id) => _items.remove(id);
}
