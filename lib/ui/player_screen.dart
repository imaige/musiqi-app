import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../player/player_controller.dart';
import '../player/player_setup.dart';
import '../player/queue_state.dart';
import 'theme.dart';
import 'track_actions.dart';
import 'track_art.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(playerControllerProvider);
    return _SwipeDownToClose(child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
            icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => Navigator.maybePop(context)),
        actions: [
          IconButton(
              icon: const Icon(Icons.queue_music),
              tooltip: S.queue,
              onPressed: () => _showQueue(context, c)),
        ],
      ),
      body: StreamBuilder<QueueState>(
        stream: c.state,
        initialData: c.value,
        builder: (context, snap) {
          final s = snap.data!;
          final cur = s.current;
          if (cur == null) return const Center(child: Text(S.nothingPlaying));
          final primary = Theme.of(context).colorScheme.primary;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(children: [
                const SizedBox(height: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, box) => Center(
                      child: TrackArt(cur,
                          size: [box.maxWidth, box.maxHeight, 360.0].reduce((a, b) => a < b ? a : b),
                          radius: 12),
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
        },
      ),
    ));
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
            itemCount: s.queue.length,
            itemBuilder: (_, i) => ListTile(
              selected: i == s.index,
              leading: TrackArt(s.queue[i], size: 40),
              title: Text(s.queue[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(s.queue[i].artist, maxLines: 1),
              onTap: () => c.jumpTo(i),
            ),
          );
        },
      ),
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
