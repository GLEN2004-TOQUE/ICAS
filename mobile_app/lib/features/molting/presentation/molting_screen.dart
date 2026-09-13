import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../data/mock/mock_data.dart';
import '../../../domain/entities/molting_event.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Past crayfish activity observations.
///
/// MOCK DATA — nothing detects molting yet. See the note in [MoltingScreen].
final moltingEventsProvider = Provider<List<MoltingEvent>>((ref) {
  return MockData.seedMoltingEvents(tankId: ref.watch(currentTankIdProvider));
});

/// Crayfish activity and molting detection.
///
/// **Deliberately not implemented yet.** Molting detection needs a camera
/// feeding frames to a YOLO model running in the Python service, and none of
/// that exists. Rather than fake detections, this screen states plainly that
/// monitoring is not active and documents the four statuses the finished system
/// will report.
///
/// Molting matters for a crayfish thesis because a freshly moulted animal is
/// soft-shelled and highly vulnerable to being eaten by tank-mates, so knowing
/// when it happens changes how the farmer manages the tank that week.
class MoltingScreen extends ConsumerWidget {
  const MoltingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(crayfishActivityProvider);
    final events = ref.watch(moltingEventsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Crayfish Activity')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _CurrentActivityCard(event: current),
          const SizedBox(height: 16),
          const _CameraPlaceholderCard(),
          const SizedBox(height: 16),
          const _StatusLegendCard(),
          const SizedBox(height: 16),
          Text(
            'Recent observations',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          for (final event in events) _ObservationTile(event: event),
        ],
      ),
    );
  }
}

/// Big current-status card.
class _CurrentActivityCard extends StatelessWidget {
  const _CurrentActivityCard({required this.event});

  final MoltingEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = event.activity.needsAttention
        ? AppColors.statusWarning
        : AppColors.statusNormal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              event.activity.label,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(event.activity.description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text(
              'Last checked ${DateTimeHelper.relative(event.detectedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the camera preview will eventually go.
class _CameraPlaceholderCard extends StatelessWidget {
  const _CameraPlaceholderCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              height: 130,
              width: double.infinity,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.videocam_off_outlined,
                    size: 34,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Camera not connected',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Automatic molting detection will use a camera above the tank and '
              'a YOLO model running in the Python service. Neither is installed '
              'yet, so the status above is simulated.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                // Disabled rather than hidden, so the planned feature is
                // discoverable during the thesis demo.
                onPressed: null,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Capture frame (coming soon)'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Explains the four statuses the finished system can report.
class _StatusLegendCard extends StatelessWidget {
  const _StatusLegendCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What ICAS will report',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            for (final activity in CrayfishActivity.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: activity.needsAttention
                              ? AppColors.statusWarning
                              : AppColors.statusNormal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activity.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            activity.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ObservationTile extends StatelessWidget {
  const _ObservationTile({required this.event});

  final MoltingEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = event.activity.needsAttention
        ? AppColors.statusWarning
        : AppColors.statusNormal;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.pest_control_outlined, color: color, size: 20),
      ),
      title: Text(
        event.activity.label,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${DateTimeHelper.formatDateTime(event.detectedAt)}'
        '${event.notes == null ? '' : '\n${event.notes}'}',
      ),
      isThreeLine: event.notes != null,
    );
  }
}
