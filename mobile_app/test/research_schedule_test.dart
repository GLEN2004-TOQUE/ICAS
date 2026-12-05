import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/domain/entities/sensor_reading.dart';
import 'package:mobile_app/domain/research/research_schedule.dart';

SensorReading _reading({
  required DateTime recordedAt,
  double temperature = 26.1,
  String uuid = 'reading-1',
  String tankId = 'tank_001',
  String recordKind = ReadingRecordKind.hourly,
}) {
  return SensorReading(
    uuid: uuid,
    tankId: tankId,
    temperature: temperature,
    ph: 7.4,
    turbidity: 12.5,
    waterLevel: 41,
    recordedAt: recordedAt,
    recordKind: recordKind,
  );
}

void main() {
  test('places an hourly reading only on the Philippine hour it was measured', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(
          recordedAt: DateTime.utc(2026, 12, 5, 6, 10),
          temperature: 26.1,
        ),
      ],
      tankId: 'tank_001',
    );

    expect(collection.hourlySlots, hasLength(14 * 24));
    expect(collection.researchSlots, hasLength(42));
    expect(collection.hourlyRecordedCount, 1);
    expect(collection.hourlyMissingCount, 14 * 24 - 1);
    expect(collection.researchRecordedCount, 0);
    expect(collection.researchMissingCount, 42);

    final recorded = collection.hourlySlots
        .where((slot) => slot.isRecorded)
        .single;
    expect(recorded.scheduledHour, DateTime.utc(2026, 12, 5, 14));
    expect(recorded.readings.single.temperature, 26.1);
    expect(recorded.researchDay, 13);
    expect(recorded.intervalNumber, 2);

    final novemberHour = collection.hourlySlots.singleWhere(
      (slot) => slot.scheduledHour == DateTime.utc(2026, 11, 23, 14),
    );
    expect(novemberHour.isRecorded, isFalse);
    expect(novemberHour.readings, isEmpty);
  });

  test('keeps 00:00 Philippine time on 23 Nov when the UTC instant is 22 Nov', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(recordedAt: DateTime.utc(2026, 11, 22, 16, 5)),
      ],
      tankId: 'tank_001',
    );

    final recorded = collection.hourlySlots
        .where((slot) => slot.isRecorded)
        .single;
    expect(recorded.scheduledHour, DateTime.utc(2026, 11, 23));
    expect(recorded.researchDay, 1);
    expect(collection.researchRecordedCount, 0);
  });

  test('research collections stay separate from hourly readings', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(
          uuid: 'hour',
          recordedAt: DateTime.utc(2026, 11, 22, 16, 2),
          temperature: 24,
        ),
        _reading(
          uuid: 'slot',
          recordedAt: DateTime.utc(2026, 11, 22, 16, 4),
          temperature: 25,
          recordKind: ReadingRecordKind.research,
        ),
      ],
      tankId: 'tank_001',
    );

    final hour = collection.hourlySlots.singleWhere((slot) => slot.isRecorded);
    expect(hour.readings.single.uuid, 'hour');

    final research = collection.researchSlots
        .singleWhere((slot) => slot.isRecorded);
    expect(research.scheduledAt, DateTime.utc(2026, 11, 23));
    expect(research.collectionNumber, 1);
    expect(research.readings.single.uuid, 'slot');
    expect(collection.days.first.recordedHours, 1);
    expect(collection.days.first.recordedCollections, 1);
    expect(collection.researchRecordedCount, 1);
    expect(collection.researchMissingCount, 41);
  });

  test('keeps every stored reading in the hour', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(
          uuid: 'later',
          recordedAt: DateTime.utc(2026, 11, 23, 0, 40),
          temperature: 27,
        ),
        _reading(
          uuid: 'earlier',
          recordedAt: DateTime.utc(2026, 11, 23, 0, 5),
          temperature: 24.5,
        ),
      ],
      tankId: 'tank_001',
    );

    final slot = collection.hourlySlots.singleWhere((slot) => slot.isRecorded);
    expect(slot.readings.map((reading) => reading.uuid), ['earlier', 'later']);
    expect(slot.readingsInHour, 2);
    expect(collection.days.first.recordedHours, 1);
  });

  test('csv uses Form A-1 with one date and eight hours per block', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(
          recordedAt: DateTime.utc(2026, 12, 5, 6, 10),
          temperature: 26.1,
        ),
      ],
      tankId: 'tank_001',
    );
    final csv = collection.toCsv();
    final lines = csv.trimRight().split('\r\n');
    final title = lines.first.replaceFirst('\uFEFF', '');

    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(title, 'Form A-1: Daily System Performance Log');
    expect(lines, hasLength(1 + (14 * 3 * 11) + (14 * 3 - 1)));
    expect(lines[1], 'Date,2026-11-23');
    expect(lines[2], 'Tank,tank_001');
    expect(
      lines[3],
      'Time,Water Level,Temperature (°C),pH Level,Turbidity,'
      'Molting Detection (Yes/No),System Alert Triggered (Yes/No),Remarks',
    );
    expect(lines[4], '00:00,,,,,,,');
    expect(lines[11], '07:00,,,,,,,');
    expect(lines[12], isEmpty);

    final recorded = lines.singleWhere((line) => line.startsWith('14:00,41,'));
    expect(recorded, '14:00,41,26.1,7.4,12.5,,No,');
    expect(
      lines.where((line) => line.contains('26.1')),
      hasLength(1),
    );
    expect(lines.where((line) => line.startsWith('research_8h,')), isEmpty);
  });

  test('a blank line separates each Form A-1 block of 8 hours', () {
    final collection = ResearchSchedule.organize(
      const <SensorReading>[],
      tankId: 'tank_001',
    );
    final lines = collection.toCsv().trimRight().split('\r\n');

    expect(lines[1], 'Date,2026-11-23');
    expect(lines[4], '00:00,,,,,,,');
    expect(lines[11], '07:00,,,,,,,');
    expect(lines[12], isEmpty);
    expect(lines[13], 'Date,2026-11-23');
    expect(lines[16], '08:00,,,,,,,');
    expect(lines[23], '15:00,,,,,,,');
    expect(lines[24], isEmpty);
    expect(lines[25], 'Date,2026-11-23');
    expect(lines[28], '16:00,,,,,,,');
    expect(lines[35], '23:00,,,,,,,');
    expect(lines[36], isEmpty);
    expect(lines[37], 'Date,2026-11-24');
  });

  test('a live snapshot is not written into the research grid', () {
    final collection = ResearchSchedule.organize(
      [
        _reading(
          recordedAt: DateTime.utc(2026, 12, 5, 6, 10),
          recordKind: ReadingRecordKind.live,
        ),
      ],
      tankId: 'tank_001',
    );

    expect(collection.hourlyRecordedCount, 0);
    expect(collection.researchRecordedCount, 0);
    expect(collection.toCsv(), isNot(contains('26.1')));
  });
}
