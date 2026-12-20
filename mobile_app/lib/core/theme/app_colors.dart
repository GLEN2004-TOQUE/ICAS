import 'package:flutter/material.dart';

import '../../domain/entities/alert.dart';
import '../../domain/entities/sensor_reading.dart';

/// The ICAS colour palette.
///
/// Blue carries the brand and healthy states; amber and red are reserved for
/// readings that need attention.
class AppColors {
  const AppColors._();

  /// Brand blue used for navigation, charts and primary actions.
  static const Color seed = Color(0xFF0F6E9B);

  /// Dark blue-gray used for headings and high-emphasis content.
  static const Color deepWater = Color(0xFF122033);

  static const Color canvas = Color(0xFFF3F6FA);
  static const Color surfaceSubtle = Color(0xFFEEF2F7);
  static const Color border = Color(0xFFDCE3EC);
  static const Color textSecondary = Color(0xFF5E6C7E);

  /// Sensor / tank status colours.
  static const Color statusNormal = Color(0xFF23845A);
  static const Color statusWarning = Color(0xFFB96B08);
  static const Color statusCritical = Color(0xFFC43D45);

  /// Connectivity indicator colours.
  static const Color online = statusNormal;
  static const Color offline = Color(0xFF7B8797);

  /// Very light tints used as card backgrounds behind status text.
  static const Color normalSurface = Color(0xFFEAF6F0);
  static const Color warningSurface = Color(0xFFFFF4E3);
  static const Color criticalSurface = Color(0xFFFFECEE);

  /// Blue tinted card and selection backgrounds.
  static const Color blueSurface = Color(0xFFEAF2FA);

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
  /// warning and critical states remain consistent; informational notices use
  /// the brand blue so they are distinct from a healthy sensor reading.
  static Color forSeverity(AlertSeverity severity) => switch (severity) {
    AlertSeverity.info => seed,
    AlertSeverity.warning => statusWarning,
    AlertSeverity.critical => statusCritical,
  };

  static Color surfaceForSeverity(AlertSeverity severity) => switch (severity) {
    AlertSeverity.info => blueSurface,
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

  static IconData forParameter(SensorParameter parameter) =>
      switch (parameter) {
        SensorParameter.temperature => Icons.thermostat,
        SensorParameter.ph => Icons.science_outlined,
        SensorParameter.turbidity => Icons.blur_on,
        SensorParameter.waterLevel => Icons.waves,
      };
}
