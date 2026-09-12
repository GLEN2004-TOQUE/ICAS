import 'package:flutter/material.dart';

import '../../domain/entities/alert.dart';
import '../../domain/entities/sensor_reading.dart';

/// The ICAS colour palette.
///
/// The palette is deliberately restrained: a water-teal brand colour plus three
/// unmistakable status colours. Status colours are chosen so that NORMAL,
/// WARNING and CRITICAL differ in brightness as well as hue, which keeps them
/// distinguishable for colour-blind readers.
class AppColors {
  const AppColors._();

  /// Brand seed colour. Material 3 derives the whole colour scheme from this.
  static const Color seed = Color(0xFF00796B);

  /// Deep water tone used for the dashboard header.
  static const Color deepWater = Color(0xFF004D40);

  /// Sensor / tank status colours.
  static const Color statusNormal = Color(0xFF2E7D32);
  static const Color statusWarning = Color(0xFFEF6C00);
  static const Color statusCritical = Color(0xFFC62828);

  /// Connectivity indicator colours.
  static const Color online = Color(0xFF2E7D32);
  static const Color offline = Color(0xFF757575);

  /// Very light tints used as card backgrounds behind status text.
  static const Color normalSurface = Color(0xFFE8F5E9);
  static const Color warningSurface = Color(0xFFFFF3E0);
  static const Color criticalSurface = Color(0xFFFFEBEE);

  /// Maps a sensor status to its colour.
  ///
  /// Defined here, once, so the sensor cards, the tank status list and the
  /// history rows can never disagree about what "warning" looks like.
  static Color forStatus(SensorStatus status) => switch (status) {
        SensorStatus.normal => statusNormal,
        SensorStatus.warning => statusWarning,
        SensorStatus.critical => statusCritical,
      };

  /// Matching pale background for a status chip.
  static Color surfaceForStatus(SensorStatus status) => switch (status) {
        SensorStatus.normal => normalSurface,
        SensorStatus.warning => warningSurface,
        SensorStatus.critical => criticalSurface,
      };

  /// Alert severities reuse the same three colours as sensor statuses, so the
  /// app only ever teaches the user one colour language.
  static Color forSeverity(AlertSeverity severity) => switch (severity) {
        AlertSeverity.info => statusNormal,
        AlertSeverity.warning => statusWarning,
        AlertSeverity.critical => statusCritical,
      };

  static Color surfaceForSeverity(AlertSeverity severity) => switch (severity) {
        AlertSeverity.info => normalSurface,
        AlertSeverity.warning => warningSurface,
        AlertSeverity.critical => criticalSurface,
      };
}

/// Icons for the four sensor parameters.
///
/// Kept next to the colours because both are purely presentational decisions
/// about the same four values.
class SensorIcons {
  const SensorIcons._();

  static IconData forParameter(SensorParameter parameter) => switch (parameter) {
        SensorParameter.temperature => Icons.thermostat,
        SensorParameter.ph => Icons.science_outlined,
        SensorParameter.turbidity => Icons.blur_on,
        SensorParameter.waterLevel => Icons.waves,
      };
}
