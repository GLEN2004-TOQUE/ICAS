import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import 'app_segmented_control.dart';

/// Switches the app between ESP32 #1 / Tank 01 and ESP32 #2 / Tank 02.
class TankSelector extends ConsumerWidget {
  const TankSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedTankIdProvider);

    return AppSegmentedControl<String>(
      options: [
        for (final tank in TankDefaults.tanks)
          AppSegmentOption(value: tank.id, label: tank.name),
      ],
      selected: selected,
      onSelected: (tankId) {
        ref.read(selectedTankIdProvider.notifier).state = tankId;
      },
    );
  }
}
