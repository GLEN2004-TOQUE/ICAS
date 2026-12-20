import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/alert.dart';
import '../../../shared/widgets/app_segmented_control.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/tank_page_header.dart';
import '../../../shared/widgets/status_badge.dart';

/// Alerts for the current tank, newest first.
///
/// Reloads itself whenever [alertChangesProvider] fires, which happens after an
/// alert is saved or marked read.
final alertsProvider = FutureProvider<List<Alert>>((ref) async {
  ref.watch(alertChangesProvider);

  return ref.watch(getAlertsProvider).call(ref.watch(currentTankIdProvider));
});

/// Optional severity filter for the alert list.
final selectedAlertSeverityProvider = StateProvider<AlertSeverity?>(
  (ref) => null,
);

/// The alerts list.
///
/// The alerts shown at first launch are seeded demo data. Real alerts will
/// arrive on `icas/tank/001/alerts` from the Python rule-based AI and be stored
/// in the same table, so this screen will display them without modification.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(alertsProvider);
    final unreadCount = ref.watch(unreadAlertCountProvider).value ?? 0;
    final selectedSeverity = ref.watch(selectedAlertSeverityProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TankPageHeader(
              title: 'Alerts',
              subtitle: 'Water-quality notices and recommendations',
              action: unreadCount > 0
                  ? TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () async {
                        await ref
                            .read(alertRepositoryProvider)
                            .markAllAsRead(ref.read(currentTankIdProvider));
                      },
                      child: const Text('Mark all read'),
                    )
                  : null,
            ),
            _AlertFilterRow(
              selected: selectedSeverity,
              onSelected: (severity) =>
                  ref.read(selectedAlertSeverityProvider.notifier).state =
                      severity,
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: switch (alertsAsync) {
                    AsyncError(:final error) => AppErrorWidget.fromError(
                      error,
                      onRetry: () => ref.invalidate(alertsProvider),
                    ),
                    AsyncLoading() => const LoadingWidget(
                      message: 'Loading alerts...',
                    ),
                    AsyncData(:final value) => _buildAlertResults(
                      context,
                      ref,
                      value,
                      selectedSeverity,
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertResults(
    BuildContext context,
    WidgetRef ref,
    List<Alert> alerts,
    AlertSeverity? selectedSeverity,
  ) {
    final filtered =
        alerts
            .where(
              (alert) =>
                  selectedSeverity == null ||
                  alert.severity == selectedSeverity,
            )
            .toList()
          ..sort((a, b) {
            final urgency = b.severity.severityRank.compareTo(
              a.severity.severityRank,
            );
            return urgency != 0 ? urgency : b.createdAt.compareTo(a.createdAt);
          });

    if (alerts.isEmpty) {
      return const EmptyState(
        title: 'No alerts',
        message: 'ICAS will notify you here when a water parameter leaves its safe range.',
        icon: Icons.notifications_none_rounded,
      );
    }
    if (filtered.isEmpty) {
      return EmptyState(
        title: 'No ${selectedSeverity!.name} alerts',
        message: 'There are no alerts in this category right now.',
        icon: Icons.notifications_none_rounded,
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(alertsProvider),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _AlertCard(
          alert: filtered[index],
          onTap: () => _openDetails(context, ref, filtered[index]),
        ),
      ),
    );
  }

  /// Opens the full alert and marks it read, because opening it *is* reading it.
  void _openDetails(BuildContext context, WidgetRef ref, Alert alert) {
    if (!alert.isRead) {
      ref.read(alertRepositoryProvider).markAsRead(alert.uuid);
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _AlertDetailsSheet(alert: alert),
    );
  }
}

/// Severity filters shown below the alerts header.
class _AlertFilterRow extends StatelessWidget {
  const _AlertFilterRow({required this.selected, required this.onSelected});

  final AlertSeverity? selected;
  final ValueChanged<AlertSeverity?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AppSegmentedControl<AlertSeverity?>(
        options: const [
          AppSegmentOption(value: null, label: 'All'),
          AppSegmentOption(value: AlertSeverity.critical, label: 'Critical'),
          AppSegmentOption(value: AlertSeverity.warning, label: 'Warning'),
          AppSegmentOption(value: AlertSeverity.info, label: 'Info'),
        ],
        selected: selected,
        onSelected: onSelected,
      ),
    );
  }
}

/// Collapsed alert: severity stripe, title, message preview and age.
class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onTap});

  final Alert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.forSeverity(alert.severity);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_iconFor(alert.severity), size: 20, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              alert.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: alert.isRead
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!alert.isRead) ...[
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        alert.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          StatusBadge(
                            label: alert.severity.label,
                            tone: _toneFor(alert.severity),
                            compact: true,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${alert.type.label} · ${DateTimeHelper.relative(alert.createdAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(AlertSeverity severity) => switch (severity) {
    AlertSeverity.info => Icons.info_outline,
    AlertSeverity.warning => Icons.warning_amber_outlined,
    AlertSeverity.critical => Icons.error_outline,
  };

  StatusTone _toneFor(AlertSeverity severity) => switch (severity) {
    AlertSeverity.info => StatusTone.info,
    AlertSeverity.warning => StatusTone.warning,
    AlertSeverity.critical => StatusTone.critical,
  };
}

/// Full alert including the recommended action.
class _AlertDetailsSheet extends StatelessWidget {
  const _AlertDetailsSheet({required this.alert});

  final Alert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              StatusBadge(
                label: alert.severity.label,
                tone: switch (alert.severity) {
                  AlertSeverity.info => StatusTone.info,
                  AlertSeverity.warning => StatusTone.warning,
                  AlertSeverity.critical => StatusTone.critical,
                },
                compact: true,
              ),
              const SizedBox(width: 8),
              Text(
                alert.type.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            alert.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            DateTimeHelper.formatDateTime(alert.createdAt),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text(alert.message, style: theme.textTheme.bodyMedium),
          if (alert.hasRecommendation) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Recommended action',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    alert.recommendation!,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
