import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../domain/entities/alert.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';

/// Alerts for the current tank, newest first.
///
/// Reloads itself whenever [alertChangesProvider] fires, which happens after an
/// alert is saved or marked read.
final alertsProvider = FutureProvider<List<Alert>>((ref) async {
  ref.watch(alertChangesProvider);

  return ref.watch(getAlertsProvider).call(ref.watch(currentTankIdProvider));
});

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: () async {
                await ref
                    .read(alertRepositoryProvider)
                    .markAllAsRead(ref.read(currentTankIdProvider));
              },
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: switch (alertsAsync) {
        AsyncError(:final error) => AppErrorWidget.fromError(
            error,
            onRetry: () => ref.invalidate(alertsProvider),
          ),
        AsyncLoading() => const LoadingWidget(message: 'Loading alerts...'),
        AsyncData(:final value) => value.isEmpty
            ? const EmptyStateWidget(
                title: 'No alerts',
                message:
                    'ICAS will notify you here when a water parameter leaves '
                    'its safe range.',
                icon: Icons.notifications_none,
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(alertsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: value.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _AlertCard(
                    alert: value[index],
                    onTap: () => _openDetails(context, ref, value[index]),
                  ),
                ),
              ),
        _ => const LoadingWidget(),
      },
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceForSeverity(alert.severity),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_iconFor(alert.severity), size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            alert.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              // Unread alerts are bolder, the same convention
                              // as an email inbox.
                              fontWeight: alert.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!alert.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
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
                        Text(
                          alert.severity.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '  \u00B7  ${alert.type.label}  \u00B7  '
                          '${DateTimeHelper.relative(alert.createdAt)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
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
}

/// Full alert including the recommended action.
class _AlertDetailsSheet extends StatelessWidget {
  const _AlertDetailsSheet({required this.alert});

  final Alert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.forSeverity(alert.severity);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceForSeverity(alert.severity),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  alert.severity.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
