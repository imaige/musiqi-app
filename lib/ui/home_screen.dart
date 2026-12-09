import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../library/providers.dart';
import 'track_list_view.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(historyProvider).value ?? const [];
    return SafeArea(
      child: TrackListView(
        recent.take(50).toList(),
        header: const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(S.recent, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}
