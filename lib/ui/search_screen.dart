import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import '../player/player_setup.dart';
import '../source/providers.dart';
import '../source/track.dart';
import 'home_screen.dart' show recentTracks;
import 'track_actions.dart';
import 'track_list_view.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctl = TextEditingController();
  Timer? _debounce;
  List<Track>? _results;
  bool _loading = false;
  String? _error;
  int _token = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _run(q));
  }

  Future<void> _run(String q) async {
    final query = q.trim();
    final token = ++_token;
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref.read(musicSourceProvider).search(query);
      if (!mounted || token != _token) return;
      setState(() {
        _results = r;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _token) return;
      setState(() {
        _error = S.searchError;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _ctl,
            onChanged: _onChanged,
            onSubmitted: _run,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: S.searchHint,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
              suffixIcon: _ctl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _ctl.clear();
                        _run('');
                      }),
            ),
          ),
        ),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    final r = _results;
    if (r == null) return _recent();
    if (r.isEmpty) return const Center(child: Text(S.noResults));
    final controller = ref.read(playerControllerProvider);
    return ListView.builder(
      itemCount: r.length,
      itemBuilder: (_, i) => TrackRow(
        track: r[i],
        onPlay: () => controller.playTracks(r, start: i),
      ),
    );
  }

  /// Recently played, shown while the search box is empty.
  Widget _recent() {
    final List<Track> recent;
    try {
      recent = recentTracks(ref.watch(historyProvider).value ?? const []);
    } catch (_) {
      return const SizedBox.shrink(); // no library (tests)
    }
    if (recent.isEmpty) return const SizedBox.shrink();
    return TrackListView(
      recent,
      header: const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Text(S.recent, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
