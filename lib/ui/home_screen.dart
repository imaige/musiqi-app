import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../source/track.dart';
import 'track_art.dart';
import 'track_list_view.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<Track> read(StreamProvider<List<Track>> p) {
      try {
        return ref.watch(p).value ?? const [];
      } catch (_) {
        return const []; // no library
      }
    }

    final recent = recentTracks(read(historyProvider));
    final top = read(mostPlayedProvider);
    final liked = read(likesProvider).take(10).toList();
    return SafeArea(
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(greetingFor(DateTime.now()),
              key: const Key('home-greeting'),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        ),
        if (recent.isEmpty && top.isEmpty && liked.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(S.homeEmpty, style: TextStyle(color: Colors.white54)),
          ),
        if (recent.isNotEmpty) _Shelf(key: const Key('home-recent'), title: S.recent, tracks: recent),
        if (top.isNotEmpty) _Shelf(key: const Key('home-top'), title: S.mostPlayed, tracks: top),
        if (liked.isNotEmpty) _Shelf(key: const Key('home-liked'), title: S.likes, tracks: liked),
      ]),
    );
  }
}

/// A titled, horizontally scrolling row of big cover cards.
class _Shelf extends ConsumerWidget {
  const _Shelf({super.key, required this.title, required this.tracks});
  final String title;
  final List<Track> tracks;

  static const _size = 140.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? art(Track t) {
      try {
        return ref.read(libraryRepoProvider).localArtFor(t);
      } catch (_) {
        return null;
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      SizedBox(
        height: _size + 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: tracks.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) {
            final t = tracks[i];
            return GestureDetector(
              onTap: () => playFrom(ref, tracks, i),
              child: SizedBox(
                width: _size,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TrackArt(t, size: _size, radius: 10, localPath: art(t)),
                  const SizedBox(height: 6),
                  Text(t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white54)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Greeting for the time of day.
String greetingFor(DateTime now) => switch (now.hour) {
      >= 5 && < 12 => S.goodMorning,
      >= 12 && < 18 => S.goodAfternoon,
      >= 18 && < 23 => S.goodEvening,
      _ => S.goodNight,
    };

/// Last [count] distinct tracks of the play history (newest first).
List<Track> recentTracks(List<Track> history, {int count = 10}) {
  final seen = <String>{};
  return [
    for (final t in history)
      if (seen.add(t.key)) t
  ].take(count).toList();
}
