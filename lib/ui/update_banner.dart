import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../update/update_checker.dart';
import '../update/update_provider.dart';

class UpdateBanner extends ConsumerStatefulWidget {
  const UpdateBanner({super.key});

  @override
  ConsumerState<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends ConsumerState<UpdateBanner> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(updateInfoProvider).value;
    if (u == null) return const SizedBox.shrink();
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            const Icon(Icons.system_update, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('${S.updateAvailable}: ${u.version}')),
            _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton(
                    onPressed: () async {
                      setState(() => _busy = true);
                      try {
                        await runInstaller(u);
                      } catch (_) {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
                    child: const Text(S.update),
                  ),
          ]),
        ),
      ),
    );
  }
}
