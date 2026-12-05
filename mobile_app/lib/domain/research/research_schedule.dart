import '../entities/sensor_reading.dart';

/// Philippine Standard Time, the clock used for this study.
const Duration philippinesOffset = Duration(hours: 8);

/// One clock hour inside the research window.
class ResearchHourSlot {
  const ResearchHourSlot({
    required this.scheduledHour,
    required this.researchDay,
    required this.intervalNumber,
    required this.readings,
  });

  /// Philippine wall-clock time at the start of this hour.
  ///
  /// The [DateTime] is stored in UTC fields so the hour does not shift when
  /// the phone's timezone changes. It is not a UTC instant.
  final DateTime scheduledHour;

  /// 1 on 23 Nov 2026 through 14 on 6 Dec 2026.
  final int researchDay;

  /// 1 = 00:00–07:59, 2 = 08:00–15:59, 3 = 16:00–23:59.
  final int intervalNumber;

  /// Every hourly document measured during this clock hour.
  final List<SensorReading> readings;

  bool get isRecorded => readings.isNotEmpty;

  int get readingsInHour => readings.length;

  DateTime get date => DateTime.utc(
    scheduledHour.year,
    scheduledHour.month,
    scheduledHour.day,
  );

  int get hour => scheduledHour.hour;

  int get intervalStartHour =>
      (intervalNumber - 1) * ResearchSchedule.hoursPerInterval;

  int get intervalEndHour =>
      intervalStartHour + ResearchSchedule.hoursPerInterval - 1;

  String get intervalLabel =>
      '${_two(intervalStartHour)}:00-${_two(intervalEndHour)}:59';
}

/// One of the 42 scheduled 8-hour collections.
class ResearchCollectionSlot {
  const ResearchCollectionSlot({
    required this.scheduledAt,
    required this.researchDay,
    required this.collectionNumber,
    required this.readings,
  });

  /// 00:00, 08:00, or 16:00 Philippine time on a study day.
  final DateTime scheduledAt;
  final int researchDay;

  /// 1 at 00:00, 2 at 08:00, 3 at 16:00.
  final int collectionNumber;
  final List<SensorReading> readings;

  bool get isRecorded => readings.isNotEmpty;

  DateTime get date => DateTime.utc(
    scheduledAt.year,
    scheduledAt.month,
    scheduledAt.day,
  );
}

/// Recorded-hour counts for one calendar day in the study.
class ResearchDaySummary {
  const ResearchDaySummary({
    required this.date,
    required this.researchDay,
    required this.recordedHours,
    required this.recordedCollections,
  });

  final DateTime date;
  final int researchDay;
  final int recordedHours;
  final int recordedCollections;
}

/// Hourly archive and 8-hour research slots for one tank.
///
/// A slot is filled only by a stored measurement of the matching kind.
/// An hourly reading does not stand in for a research collection, and an
/// empty slot stays empty.
class ResearchCollection {
  const ResearchCollection({
    required this.tankId,
    required this.hourlySlots,
    required this.researchSlots,
    required this.days,
    required this.outsideReadings,
    required this.reachedLoadLimit,
  });

  final String tankId;
  final List<ResearchHourSlot> hourlySlots;
  final List<ResearchCollectionSlot> researchSlots;
  final List<ResearchDaySummary> days;

  /// Stored measurements from outside 23 Nov 2026 – 6 Dec 2026.
  final List<SensorReading> outsideReadings;
  final bool reachedLoadLimit;

  int get hourlyRecordedCount =>
      hourlySlots.where((slot) => slot.isRecorded).length;

  int get hourlyMissingCount => hourlySlots.length - hourlyRecordedCount;

  int get researchRecordedCount =>
      researchSlots.where((slot) => slot.isRecorded).length;

  int get researchMissingCount =>
      researchSlots.length - researchRecordedCount;

  String get fileName =>
      'ICAS_${tankId}_history_2026-11-23_to_2026-12-06.csv';

  List<List<String>> dataRows() {
    final rows = <List<String>>[];
    if (hourlySlots.isEmpty) return rows;
    rows.add(const ['Form A-1: Daily System Performance Log']);
    for (var index = 0; index < hourlySlots.length; index++) {
      final slot = hourlySlots[index];
      final startOfBlock = index % ResearchSchedule.hoursPerInterval == 0;
      if (startOfBlock) {
        if (index > 0) rows.add(const []);
        rows.add(['Date', _date(slot.date)]);
        if (tankId.isNotEmpty) rows.add(['Tank', tankId]);
        rows.add(_formHeaders);
      }
      rows.add(_formHourRow(slot));
    }
    final extras = [...outsideReadings]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final outsideHourly = [
      for (final reading in extras)
        if (reading.recordKind != ReadingRecordKind.research) reading,
    ];
    if (outsideHourly.isNotEmpty) {
      rows.add(const []);
      rows.add(const ['Readings outside the study window']);
      for (final reading in outsideHourly) {
        final wall = ResearchSchedule.philippinesTime(reading.recordedAt);
        rows.add(['Date', _date(wall)]);
        rows.add(['Tank', reading.tankId]);
        rows.add(_formHeaders);
        rows.add(_formReadingRow('${_two(wall.hour)}:${_two(wall.minute)}', reading));
      }
    }
    return rows;
  }

  String toCsv() => ResearchSchedule.combinedCsv([this]);
}

const List<String> _formHeaders = [
  'Time',
  'Water Level',
  'Temperature (°C)',
  'pH Level',
  'Turbidity',
  'Molting Detection (Yes/No)',
  'System Alert Triggered (Yes/No)',
  'Remarks',
];

List<String> _formHourRow(ResearchHourSlot slot) {
  if (slot.readings.isEmpty) {
    return ['${_two(slot.hour)}:00', '', '', '', '', '', '', ''];
  }
  return _formReadingRow('${_two(slot.hour)}:00', slot.readings.last);
}

List<String> _formReadingRow(String time, SensorReading reading) {
  final alert = reading.overallStatus == SensorStatus.normal ? 'No' : 'Yes';
  return [
    time,
    reading.waterLevel.toStringAsFixed(0),
    reading.temperature.toStringAsFixed(1),
    reading.ph.toStringAsFixed(1),
    reading.turbidity.toStringAsFixed(1),
    '',
    alert,
    '',
  ];
}

String _csvField(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _two(int value) => value.toString().padLeft(2, '0');

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}-${_two(value.day)}';


/// Builds the 14-day hourly grid and the 42 research slots from stored readings.
class ResearchSchedule {
  const ResearchSchedule._();

  static final DateTime periodStart = DateTime.utc(2026, 11, 23);
  static final DateTime periodEndExclusive = DateTime.utc(2026, 12, 7);

  static const int hoursPerInterval = 8;
  static const int intervalsPerDay = 3;
  static const int hoursPerDay = 24;
  static const int dayCount = 14;
  static const List<int> collectionHours = [0, 8, 16];

  static const String combinedFileName =
      'ICAS_both_tanks_history_2026-11-23_to_2026-12-06.csv';

  /// Clock fields of [instant] in Philippine Standard Time.
  ///
  /// The result uses UTC fields as a wall clock. Do not convert it with
  /// `toLocal()`.
  static DateTime philippinesTime(DateTime instant) {
    final shifted = instant.toUtc().add(philippinesOffset);
    return DateTime.utc(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  static ResearchCollection organize(
    List<SensorReading> readings, {
    String tankId = '',
    int loadedRowCount = 0,
    int loadLimit = 0,
  }) {
    final hourlyGroups = <String, List<SensorReading>>{};
    final researchGroups = <String, List<SensorReading>>{};
    final outside = <SensorReading>[];

    for (final reading in readings) {
      if (tankId.isNotEmpty && reading.tankId != tankId) continue;
      final isHourly = reading.recordKind == ReadingRecordKind.hourly;
      final isResearch = reading.recordKind == ReadingRecordKind.research;
      if (!isHourly && !isResearch) continue;

      final wall = philippinesTime(reading.recordedAt);
      final inWindow =
          !wall.isBefore(periodStart) && wall.isBefore(periodEndExclusive);
      if (!inWindow) {
        outside.add(reading);
        continue;
      }

      final key = '${wall.year}-${wall.month}-${wall.day}-${wall.hour}';
      final target = isResearch ? researchGroups : hourlyGroups;
      target.putIfAbsent(key, () => []).add(reading);
    }

    final hourlySlots = <ResearchHourSlot>[];
    final researchSlots = <ResearchCollectionSlot>[];
    for (var day = 0; day < dayCount; day++) {
      final date = DateTime.utc(
        periodStart.year,
        periodStart.month,
        periodStart.day + day,
      );
      for (var hour = 0; hour < hoursPerDay; hour++) {
        final scheduled = DateTime.utc(date.year, date.month, date.day, hour);
        final key = '${scheduled.year}-${scheduled.month}-${scheduled.day}-$hour';
        hourlySlots.add(
          ResearchHourSlot(
            scheduledHour: scheduled,
            researchDay: day + 1,
            intervalNumber: hour ~/ hoursPerInterval + 1,
            readings: _sorted(hourlyGroups[key]),
          ),
        );
      }
      for (var index = 0; index < collectionHours.length; index++) {
        final hour = collectionHours[index];
        final scheduled = DateTime.utc(date.year, date.month, date.day, hour);
        final key = '${scheduled.year}-${scheduled.month}-${scheduled.day}-$hour';
        researchSlots.add(
          ResearchCollectionSlot(
            scheduledAt: scheduled,
            researchDay: day + 1,
            collectionNumber: index + 1,
            readings: _sorted(researchGroups[key]),
          ),
        );
      }
    }

    return ResearchCollection(
      tankId: tankId,
      hourlySlots: hourlySlots,
      researchSlots: researchSlots,
      days: _days(hourlySlots, researchSlots),
      outsideReadings: outside,
      reachedLoadLimit: loadLimit > 0 && loadedRowCount >= loadLimit,
    );
  }

  static String combinedCsv(List<ResearchCollection> collections) {
    final buffer = StringBuffer('\uFEFF');
    for (var index = 0; index < collections.length; index++) {
      if (index > 0) buffer.writeln();
      final collection = collections[index];
      for (final row in collection.dataRows()) {
        if (row.isEmpty) {
          buffer.writeln();
          continue;
        }
        buffer.writeln(row.map(_csvField).join(','));
      }
    }
    return buffer.toString().replaceAll('\n', '\r\n');
  }

  static List<SensorReading> _sorted(List<SensorReading>? readings) {
    if (readings == null || readings.isEmpty) return const [];
    final ordered = [...readings]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    return ordered;
  }

  static List<ResearchDaySummary> _days(
    List<ResearchHourSlot> hourlySlots,
    List<ResearchCollectionSlot> researchSlots,
  ) {
    final summaries = <ResearchDaySummary>[];
    for (var day = 0; day < dayCount; day++) {
      final hours = hourlySlots.skip(day * hoursPerDay).take(hoursPerDay);
      final collections = researchSlots
          .skip(day * intervalsPerDay)
          .take(intervalsPerDay);
      summaries.add(
        ResearchDaySummary(
          date: hours.first.date,
          researchDay: day + 1,
          recordedHours: hours.where((slot) => slot.isRecorded).length,
          recordedCollections: collections.where((slot) => slot.isRecorded).length,
        ),
      );
    }
    return summaries;
  }
}
