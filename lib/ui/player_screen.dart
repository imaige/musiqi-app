import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../lyrics/lyrics.dart';
import '../player/player_controller.dart';
import '../player/player_setup.dart';
import '../player/queue_state.dart';
import '../source/track.dart';
import 'art_colors.dart';
import 'theme.dart';
import 'track_actions.dart';
import 'track_art.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  bool _lyrics = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(playerControllerProvider);
    final hasLyrics = ref.watch(lyricsServiceProvider) != null;
    return _SwipeDownToClose(
      child: StreamBuilder<QueueState>(
        stream: c.state,
        initialData: c.value,
        builder: (context, snap) {
          final s = snap.data!;
          final cur = s.current;
          final scheme = cur == null ? null : ref.watch(artColorsProvider(cur)).value;
          final base = Theme.of(context);
          return Theme(
            data: scheme == null ? base : base.copyWith(colorScheme: scheme.copyWith(surface: Colors.black)),
            child: AnimatedContainer(
              key: const Key('player-bg'),
              duration: const Duration(milliseconds: 600),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [scheme?.primaryContainer ?? Colors.black, Colors.black],
                ),
              ),
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  leading: IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: () => Navigator.maybePop(context)),
                  actions: [
                    if (hasLyrics && cur != null)
                      IconButton(
                        key: const Key('btn-lyrics'),
                        icon: Icon(_lyrics ? Icons.album : Icons.lyrics_outlined),
                        tooltip: S.lyrics,
                        onPressed: () => setState(() => _lyrics = !_lyrics),
                      ),
                    IconButton(
                        icon: const Icon(Icons.queue_music),
                        tooltip: S.queue,
                        onPressed: () => _showQueue(context, c)),
                  ],
                ),
                body: cur == null
                    ? const Center(child: Text(S.nothingPlaying))
                    : _body(context, c, s, cur, hasLyrics),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, PlayerController c, QueueState s, Track cur, bool hasLyrics) {
    final primary = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(children: [
          const SizedBox(height: 8),
          Expanded(
            child: _lyrics
                ? _LyricsView(cur, c)
                : GestureDetector(
                    onTap: hasLyrics ? () => setState(() => _lyrics = true) : null,
                    child: LayoutBuilder(
                      builder: (_, box) => Center(
                        child: TrackArt(cur,
                            size: [box.maxWidth, box.maxHeight, 360.0].reduce((a, b) => a < b ? a : b),
                            radius: 12),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          Text(cur.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(cur.artist, style: const TextStyle(color: Colors.white70)),
          if (s.error != null) ...[
            const SizedBox(height: 8),
            Text(s.error!,
                key: const Key('player-error'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent)),
            if (s.errorDetail?.isNotEmpty ?? false)
              Text(s.errorDetail!,
                  key: const Key('player-error-detail'),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ],
          const SizedBox(height: 16),
          _Progress(c, cur.duration),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(
              key: const Key('btn-shuffle'),
              icon: Icon(Icons.shuffle, color: s.shuffle ? primary : null),
              onPressed: () => c.setShuffle(!s.shuffle),
            ),
            IconButton(
                key: const Key('btn-prev'),
                iconSize: 36,
                icon: const Icon(Icons.skip_previous),
                onPressed: c.previous),
            IconButton.filled(
              key: const Key('btn-play'),
              iconSize: 44,
              icon: Icon(s.playing ? Icons.pause : Icons.play_arrow),
              onPressed: c.togglePlay,
            ),
            IconButton(
                key: const Key('btn-next'),
                iconSize: 36,
                icon: const Icon(Icons.skip_next),
                onPressed: c.next),
            IconButton(
              key: const Key('btn-repeat'),
              icon: Icon(s.repeat == PlayRepeat.one ? Icons.repeat_one : Icons.repeat,
                  color: s.repeat == PlayRepeat.off ? null : primary),
              // off -> all -> one -> off
              onPressed: () => c.setRepeat(switch (s.repeat) {
                PlayRepeat.off => PlayRepeat.all,
                PlayRepeat.all => PlayRepeat.one,
                PlayRepeat.one => PlayRepeat.off,
              }),
            ),
          ]),
          ref.watch(trackActionsProvider).playerExtras(context, ref, cur),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showQueue(BuildContext context, PlayerController c) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => StreamBuilder<QueueState>(
        stream: c.state,
        initialData: c.value,
        builder: (_, snap) {
          final s = snap.data!;
          return ListView.builder(
            itemCount: s.queue.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return SwitchListTile(
                  key: const Key('autoplay-switch'),
                  secondary: const Icon(Icons.all_inclusive),
                  title: const Text(S.autoplay),
                  subtitle: const Text(S.autoplayHint),
                  value: s.autoplay,
                  onChanged: c.setAutoplay,
                );
              }
              final q = i - 1;
              return ListTile(
                selected: q == s.index,
                leading: TrackArt(s.queue[q], size: 40),
                title: Text(s.queue[q].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(s.queue[q].artist, maxLines: 1),
                onTap: () => c.jumpTo(q),
              );
            },
          );
        },
      ),
    );
  }
}

/// Lyrics in place of the cover. Synced lines follow the song, the sung
/// line is bright and kept in view; tapping a line seeks there.
class _LyricsView extends ConsumerStatefulWidget {
  const _LyricsView(this.track, this.c);
  final Track track;
  final PlayerController c;

  @override
  ConsumerState<_LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<_LyricsView> {
  List<GlobalKey> _keys = const [];
  int _shown = -1;

  void _follow(int idx) {
    if (idx == _shown || idx < 0 || idx >= _keys.length) return;
    _shown = idx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[idx].currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, alignment: 0.4, duration: const Duration(milliseconds: 300));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(lyricsProvider(widget.track));
    if (async.isLoading) return const Center(child: CircularProgressIndicator());
    final l = async.value;
    if (l == null || (l.synced.isEmpty && l.plain.trim().isEmpty)) {
      return const Center(child: Text(S.noLyrics, style: TextStyle(color: Colors.white54)));
    }
    if (l.synced.isEmpty) {
      return SingleChildScrollView(
        child: Text(l.plain,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.6)),
      );
    }
    if (_keys.length != l.synced.length) {
      _keys = [for (final _ in l.synced) GlobalKey()];
      _shown = -1;
    }
    return StreamBuilder<Duration>(
      stream: widget.c.backend.positionStream,
      initialData: widget.c.backend.position,
      builder: (_, snap) {
        final idx = lyricIndexAt(l.synced, snap.data ?? Duration.zero);
        _follow(idx);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(children: [
            for (var i = 0; i < l.synced.length; i++)
              GestureDetector(
                key: _keys[i],
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.c.seek(l.synced[i].at),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(
                      fontSize: i == idx ? 24 : 20,
                      fontWeight: i == idx ? FontWeight.bold : FontWeight.w500,
                      color: i == idx ? Colors.white : Colors.white38,
                      height: 1.3,
                    ),
                    child: Text(
                      l.synced[i].text.isEmpty ? '\u266A' : l.synced[i].text,
                      key: i == idx ? const Key('lyric-now') : null,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _Progress extends StatefulWidget {
  const _Progress(this.c, this.fallbackDuration);
  final PlayerController c;
  final Duration? fallbackDuration;

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: widget.c.backend.positionStream,
      initialData: widget.c.backend.position,
      builder: (_, snap) {
        final total = widget.c.backend.duration ?? widget.fallbackDuration ?? Duration.zero;
        final pos = snap.data ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        final value = (_drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max <= 0 ? 0.0 : max);
        return Column(children: [
          Slider(
            value: max <= 0 ? 0 : value,
            max: max <= 0 ? 1 : max,
            onChanged: max <= 0 ? null : (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              widget.c.seek(Duration(milliseconds: v.round()));
              setState(() => _drag = null);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(formatDuration(Duration(milliseconds: value.round())),
                  style: const TextStyle(fontSize: 12)),
              Text(formatDuration(total), style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ]);
      },
    );
  }
}

/// Drag the player down to shrink it back to the mini player.
class _SwipeDownToClose extends StatefulWidget {
  const _SwipeDownToClose({required this.child});
  final Widget child;

  @override
  State<_SwipeDownToClose> createState() => _SwipeDownToCloseState();
}

class _SwipeDownToCloseState extends State<_SwipeDownToClose> with SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
    ..addListener(() => setState(() => _dy = _from * (1 - _back.value)));
  double _dy = 0;
  double _from = 0;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onVerticalDragStart: (_) => _back.stop(),
      onVerticalDragUpdate: (d) => setState(() => _dy = (_dy + d.delta.dy).clamp(0.0, double.infinity)),
      onVerticalDragEnd: (d) {
        final h = MediaQuery.sizeOf(context).height;
        if (_dy > h * 0.2 || (d.primaryVelocity ?? 0) > 700) {
          Navigator.maybePop(context);
        } else {
          _from = _dy;
          _back.forward(from: 0);
        }
      },
      child: Transform.translate(offset: Offset(0, _dy), child: widget.child),
    );
  }
}
