import '../../core/constants/app_constants.dart';

/// How healthy a single measurement is.
enum SensorStatus {
  normal,
  warning,
  critical;

  /// Uppercase label shown on the cards, e.g. `NORMAL`.
  String get label => switch (this) {
    SensorStatus.normal => 'NORMAL',
    SensorStatus.warning => 'WARNING',
    SensorStatus.critical => 'CRITICAL',
  };

  /// Sentence-case label used inside the tank status list, e.g. `Normal`.
  String get sentenceLabel => switch (this) {
    SensorStatus.normal => 'Normal',
    SensorStatus.warning => 'Warning',
    SensorStatus.critical => 'Critical',
  };

  /// Used to pick the worst status across several parameters.
  int get severityRank => switch (this) {
    SensorStatus.normal => 0,
    SensorStatus.warning => 1,
    SensorStatus.critical => 2,
  };
}

/// Whether a row has reached Firebase yet.
enum SyncStatus { pending, synced, failed }

/// How a stored reading is meant to be used.
///
/// [live] is the current tank snapshot and is replaced in place.
/// [hourly] is one permanent sample for a clock hour.
/// [research] is one permanent 8-hour collection slot.
class ReadingRecordKind {
  const ReadingRecordKind._();

  static const String live = 'live';
  static const String hourly = 'hourly';
  static const String research = 'research_8h';
}

/// The four water-quality parameters the ESP32 measures.
///
/// Having this as an enum means the dashboard, history screen and AI assistant
/// can all loop over `SensorParameter.values` instead of repeating the same
/// four blocks of code.
enum SensorParameter {
  temperature,
  ph,
  turbidity,
  waterLevel;

  /// Human-readable name.
  String get label => switch (this) {
    SensorParameter.temperature => 'Temperature',
    SensorParameter.ph => 'pH Level',
    SensorParameter.turbidity => 'Turbidity',
    SensorParameter.waterLevel => 'Water Level',
  };

  /// Shorter name for tight spaces such as the tank status list.
  String get shortLabel => switch (this) {
    SensorParameter.temperature => 'Temperature',
    SensorParameter.ph => 'pH',
    SensorParameter.turbidity => 'Turbidity',
    SensorParameter.waterLevel => 'Water Level',
  };

  String get unit => switch (this) {
    SensorParameter.temperature => '\u00B0C',
    SensorParameter.ph => '',
    SensorParameter.turbidity => 'NTU',
    SensorParameter.waterLevel => 'cm',
  };

  /// Number of decimals to display.
  int get decimals => switch (this) {
    SensorParameter.temperature => 1,
    SensorParameter.ph => 1,
    SensorParameter.turbidity => 1,
    SensorParameter.waterLevel => 0,
  };

  /// The healthy band for this parameter.
  SensorThreshold get threshold => switch (this) {
    SensorParameter.temperature => SensorThresholds.temperature,
    SensorParameter.ph => SensorThresholds.ph,
    SensorParameter.turbidity => SensorThresholds.turbidity,
    SensorParameter.waterLevel => SensorThresholds.waterLevel,
  };

  /// Classifies a raw value against [threshold].
  SensorStatus evaluate(double value) {
    final t = threshold;
    if (value >= t.normalMin && value <= t.normalMax) {
      return SensorStatus.normal;
    }
    if (value >= t.warningMin && value <= t.warningMax) {
      return SensorStatus.warning;
    }
    return SensorStatus.critical;
  }
}

/// One complete measurement taken by the ESP32 at a single moment.
///
/// This is a plain immutable value object: no JSON, no SQL. Serialisation lives
/// in `SensorReadingModel` so the domain layer stays independent of storage.
class SensorReading {
  const SensorReading({
    this.id,
    required this.uuid,
    required this.tankId,
    required this.temperature,
    required this.ph,
    required this.turbidity,
    required this.waterLevel,
    required this.recordedAt,
    this.syncStatus = SyncStatus.pending,
    this.recordKind = ReadingRecordKind.live,
  });

  /// SQLite row id. Null before the reading has been saved.
  final int? id;

  /// Device-generated identifier, reused as the Firestore document id.
  final String uuid;

  final String tankId;
  final double temperature;
  final double ph;
  final double turbidity;
  final double waterLevel;
  final DateTime recordedAt;
  final SyncStatus syncStatus;

  /// [ReadingRecordKind.live], [ReadingRecordKind.hourly], or
  /// [ReadingRecordKind.research]. Live snapshots are not historical records.
  final String recordKind;

  /// Reads one parameter without a switch at every call site.
  double valueOf(SensorParameter parameter) => switch (parameter) {
    SensorParameter.temperature => temperature,
    SensorParameter.ph => ph,
    SensorParameter.turbidity => turbidity,
    SensorParameter.waterLevel => waterLevel,
  };

  /// Status of a single parameter.
  SensorStatus statusOf(SensorParameter parameter) =>
      parameter.evaluate(valueOf(parameter));

  /// Value formatted with its unit, e.g. `25.4 °C` or `7.2`.
  String formattedValue(SensorParameter parameter) {
    final text = valueOf(parameter).toStringAsFixed(parameter.decimals);
    return parameter.unit.isEmpty ? text : '$text ${parameter.unit}';
  }

  /// The worst status across all four parameters, used as the tank's
  /// overall condition.
  SensorStatus get overallStatus {
    var worst = SensorStatus.normal;
    for (final parameter in SensorParameter.values) {
      final status = statusOf(parameter);
      if (status.severityRank > worst.severityRank) worst = status;
    }
    return worst;
  }

  /// Every parameter that is not currently NORMAL.
  List<SensorParameter> get problemParameters => SensorParameter.values
      .where((parameter) => statusOf(parameter) != SensorStatus.normal)
      .toList();

  SensorReading copyWith({
    int? id,
    String? uuid,
    String? tankId,
    double? temperature,
    double? ph,
    double? turbidity,
    double? waterLevel,
    DateTime? recordedAt,
    SyncStatus? syncStatus,
    String? recordKind,
  }) {
    return SensorReading(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      tankId: tankId ?? this.tankId,
      temperature: temperature ?? this.temperature,
      ph: ph ?? this.ph,
      turbidity: turbidity ?? this.turbidity,
      waterLevel: waterLevel ?? this.waterLevel,
      recordedAt: recordedAt ?? this.recordedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      recordKind: recordKind ?? this.recordKind,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SensorReading && other.uuid == uuid;

  @override
  int get hashCode => uuid.hashCode;
}
