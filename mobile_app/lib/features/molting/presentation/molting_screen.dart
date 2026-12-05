import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'live_mjpeg_view.dart';

import '../../../core/constants/app_constants.dart';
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

/// Crayfish activity and the live Raspberry Pi camera.
///
/// The picture is the Pi camera feed behind [CameraConfig.streamUrl].
/// Chrome opens the website. This screen reads the JPEG frames directly,
/// because the phone's built-in page viewer leaves that box black.
/// The status cards on this screen are still the in-app history.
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
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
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

/// Address of the Pi stream currently shown on this screen.
final cameraStreamUrlProvider = StateProvider<String>(
  (ref) => CameraConfig.streamUrl.trim(),
);

/// Bumped when Show camera is tapped so the feed connects again.
final cameraReloadProvider = StateProvider<int>((ref) => 0);

/// Live view from the Raspberry Pi camera feed.
class _CameraPlaceholderCard extends ConsumerStatefulWidget {
  const _CameraPlaceholderCard();

  @override
  ConsumerState<_CameraPlaceholderCard> createState() =>
      _CameraPlaceholderCardState();
}

class _CameraPlaceholderCardState
    extends ConsumerState<_CameraPlaceholderCard> {
  late final TextEditingController _addressController;
  String? _addressError;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: CameraConfig.streamUrl);
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  void _showStream() {
    final url = _addressController.text.trim();
    if (yoloFeedUri(url) == null) {
      setState(() {
        _addressError = 'Use a full address, like http://192.168.18.170:5001/';
      });
      return;
    }
    setState(() => _addressError = null);
    ref.read(cameraStreamUrlProvider.notifier).state = url;
    ref.read(cameraReloadProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streamUrl = ref.watch(cameraStreamUrlProvider);
    final reload = ref.watch(cameraReloadProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live camera',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 240,
                width: double.infinity,
                child: streamUrl.isEmpty
                    ? _CameraWaiting(theme: theme)
                    : LiveMjpegView(
                        key: ValueKey('$streamUrl#$reload'),
                        pageUrl: streamUrl,
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Close Chrome first. The Pi camera serves one viewer at a time.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Pi stream address',
                hintText: 'http://192.168.18.170:5001/',
                errorText: _addressError,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _showStream(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _showStream,
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Show camera'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraWaiting extends StatelessWidget {
  const _CameraWaiting({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.videocam_outlined,
              size: 34,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'Enter the Pi address below',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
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
      leading: Icon(Icons.pest_control_outlined, color: color, size: 22),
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
