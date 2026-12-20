import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import 'status_badge.dart';

/// Compact internet status pill used in the main page headers.
class ConnectionStatusBadge extends ConsumerWidget {
  const ConnectionStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Treat "still checking" as offline until the first connectivity result.
    final isOnline = ref.watch(isOnlineProvider).value ?? false;
    final label = isOnline ? 'Online' : 'Offline';

    return Semantics(
      label: 'Internet $label',
      child: StatusBadge(
        label: label,
        tone: isOnline ? StatusTone.normal : StatusTone.neutral,
        compact: true,
      ),
    );
  }
}
