import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../domain/entities/sensor_reading.dart';
import 'status_badge.dart';

/// Production-style monitoring chart with clear axes and a visible safe band.
///
/// The chart is drawn with Flutter canvas APIs, so it remains lightweight and
/// uses the same offline readings as the rest of the application.
class MonitoringChartCard extends StatelessWidget {
  const MonitoringChartCard({
    super.key,
    required this.readings,
    required this.parameter,
    this.periodLabel = 'Last 24 hours',
    this.useLast24Hours = true,
    this.showDateLabels = false,
    this.showHeader = true,
    this.chartHeight = 184,
  });

  final List<SensorReading> readings;
  final SensorParameter parameter;
  final String periodLabel;
  final bool useLast24Hours;
  final bool showDateLabels;
  final bool showHeader;
  final double chartHeight;

  static List<SensorReading> last24Hours(List<SensorReading> readings) {
    if (readings.isEmpty) return const [];
    final sorted = readings.toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final cutoff = sorted.last.recordedAt.subtract(const Duration(hours: 24));
    return sorted
        .where((reading) => !reading.recordedAt.isBefore(cutoff))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sortedReadings =
        (useLast24Hours ? last24Hours(readings) : readings).toList()
          ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final values = sortedReadings
        .map((reading) => reading.valueOf(parameter))
        .toList(growable: false);
    final times = sortedReadings
        .map((reading) => reading.recordedAt)
        .toList(growable: false);
    final latest = sortedReadings.isEmpty ? null : sortedReadings.last;
    final latestStatus = latest?.statusOf(parameter);
    final threshold = parameter.threshold;
    final axisRange = _axisRange(parameter, values);
    final lineColor = switch (latestStatus) {
      SensorStatus.warning => AppColors.statusWarning,
      SensorStatus.critical => AppColors.statusCritical,
      _ => theme.colorScheme.primary,
    };
    final unitLabel = parameter.unit.isEmpty ? 'Unitless' : parameter.unit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showHeader) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          parameter.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$periodLabel · $unitLabel · ${values.length} samples',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  StatusBadge.sensor(latestStatus, compact: true),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            SizedBox(
              height: chartHeight,
              child: values.isEmpty
                  ? Center(
                      child: Text(
                        'No readings in this period',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : CustomPaint(
                      painter: _TrendChartPainter(
                        values: values,
                        times: times,
                        minimum: axisRange.$1,
                        maximum: axisRange.$2,
                        safeMinimum: threshold.normalMin,
                        safeMaximum: threshold.normalMax,
                        decimals: parameter == SensorParameter.ph ? 1 : 0,
                        lineColor: lineColor,
                        gridColor: theme.colorScheme.outlineVariant,
                        labelColor: theme.colorScheme.onSurfaceVariant,
                        safeBandColor: AppColors.normalSurface,
                        textDirection: Directionality.of(context),
                        showDateLabels: showDateLabels,
                      ),
                    ),
            ),
            if (latest != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.statusNormal,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Safe ${_rangeText(threshold.normalMin, threshold.normalMax)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${latest.formattedValue(parameter)}  ·  ${_formatTime(latest.recordedAt)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  (double, double) _axisRange(SensorParameter parameter, List<double> values) {
    final base = switch (parameter) {
      SensorParameter.temperature => (16.0, 32.0),
      SensorParameter.ph => (5.0, 9.0),
      SensorParameter.turbidity => (0.0, 40.0),
      SensorParameter.waterLevel => (20.0, 80.0),
    };
    if (values.isEmpty) return base;
    final lowest = values.reduce(math.min);
    final highest = values.reduce(math.max);
    final span = math.max(base.$2 - base.$1, highest - lowest).toDouble();
    final padding = span * 0.08;
    return (
      math.min(base.$1, lowest - padding).toDouble(),
      math.max(base.$2, highest + padding).toDouble(),
    );
  }

  String _rangeText(double low, double high) {
    final decimals = parameter.decimals;
    final unit = parameter.unit.isEmpty ? '' : ' ${parameter.unit}';
    return '${low.toStringAsFixed(decimals)}–${high.toStringAsFixed(decimals)}$unit';
  }

  static String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}

/// Compatibility name retained for existing imports.
class SensorTrendChart extends MonitoringChartCard {
  const SensorTrendChart({
    super.key,
    required super.readings,
    required super.parameter,
    super.periodLabel,
    super.useLast24Hours,
    super.showDateLabels,
    super.showHeader,
    super.chartHeight,
  });

  static List<SensorReading> last24Hours(List<SensorReading> readings) =>
      MonitoringChartCard.last24Hours(readings);
}

class _TrendChartPainter extends CustomPainter {
  const _TrendChartPainter({
    required this.values,
    required this.times,
    required this.minimum,
    required this.maximum,
    required this.safeMinimum,
    required this.safeMaximum,
    required this.decimals,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.safeBandColor,
    required this.textDirection,
    required this.showDateLabels,
  });

  final List<double> values;
  final List<DateTime> times;
  final double minimum;
  final double maximum;
  final double safeMinimum;
  final double safeMaximum;
  final int decimals;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final Color safeBandColor;
  final TextDirection textDirection;
  final bool showDateLabels;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 42.0;
    const right = 8.0;
    const top = 8.0;
    const bottom = 28.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      math.max(left + 1, size.width - right).toDouble(),
      math.max(top + 1, size.height - bottom).toDouble(),
    );
    final range = math.max(maximum - minimum, 0.0001).toDouble();
    double yFor(double value) =>
        plot.bottom - ((value - minimum) / range) * plot.height;

    final clippedSafeTop = yFor(safeMaximum).clamp(plot.top, plot.bottom);
    final clippedSafeBottom = yFor(safeMinimum).clamp(plot.top, plot.bottom);
    canvas.drawRect(
      Rect.fromLTRB(plot.left, clippedSafeTop, plot.right, clippedSafeBottom),
      Paint()..color = safeBandColor.withValues(alpha: 0.72),
    );

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var step = 0; step <= 4; step++) {
      final fraction = step / 4;
      final y = plot.bottom - plot.height * fraction;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _drawLabel(
        canvas,
        (minimum + range * fraction).toStringAsFixed(decimals),
        Offset(0, y - 7),
        maxWidth: left - 7,
        align: TextAlign.right,
      );
    }

    if (times.isNotEmpty) {
      for (var step = 0; step <= 2; step++) {
        final x = plot.left + plot.width * step / 2;
        final index = ((times.length - 1) * step / 2).round();
        final label = showDateLabels
            ? _formatDate(times[index])
            : _formatHour(times[index]);
        const labelWidth = 54.0;
        final labelX = step == 0
            ? plot.left
            : step == 2
            ? plot.right - labelWidth
            : x - labelWidth / 2;
        _drawLabel(
          canvas,
          label,
          Offset(labelX, plot.bottom + 8),
          maxWidth: labelWidth,
          align: TextAlign.center,
        );
      }
    }

    if (values.isEmpty) return;
    final points = <Offset>[
      for (var index = 0; index < values.length; index++)
        Offset(
          values.length == 1
              ? plot.center.dx
              : plot.left + plot.width * index / (values.length - 1),
          yFor(values[index]).clamp(plot.top, plot.bottom),
        ),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(points.last, 5, Paint()..color = Colors.white);
    canvas.drawCircle(points.last, 3.5, Paint()..color = lineColor);
  }

  String _formatHour(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$hour ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  String _formatDate(DateTime time) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = time.toLocal();
    return '${months[local.month - 1]} ${local.day}';
  }

  void _drawLabel(
    Canvas canvas,
    String label,
    Offset offset, {
    required double maxWidth,
    required TextAlign align,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: labelColor,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: textDirection,
      textAlign: align,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.times != times ||
      oldDelegate.minimum != minimum ||
      oldDelegate.maximum != maximum ||
      oldDelegate.safeMinimum != safeMinimum ||
      oldDelegate.safeMaximum != safeMaximum ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.safeBandColor != safeBandColor ||
      oldDelegate.decimals != decimals ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.showDateLabels != showDateLabels;
}
