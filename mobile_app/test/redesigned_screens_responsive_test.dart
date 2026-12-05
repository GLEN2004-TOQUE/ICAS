import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/providers/app_providers.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/domain/entities/sensor_reading.dart';
import 'package:mobile_app/domain/research/research_schedule.dart';
import 'package:mobile_app/features/dashboard/presentation/dashboard_controller.dart';
import 'package:mobile_app/features/sensor_history/presentation/sensor_history_controller.dart';
import 'package:mobile_app/features/sensor_history/presentation/sensor_history_screen.dart';
import 'package:mobile_app/features/settings/presentation/settings_screen.dart';
import 'package:mobile_app/features/tank_monitoring/presentation/tank_monitoring_screen.dart';

void main() {
  setUpAll(_loadFlutterFonts);

  final readings = List.generate(
    12,
    (index) => SensorReading(
      uuid: 'responsive-reading-$index',
      tankId: 'tank_001',
      temperature: 24.8 + index * 0.08,
      ph: 7.0 + index * 0.01,
      turbidity: 17 + index * 0.1,
      waterLevel: 42 + index * 0.1,
      recordedAt: DateTime(2026, 9, 21, 8).add(Duration(hours: index)),
    ),
  ).reversed.toList();

  Future<void> pumpFeature(WidgetTester tester, Widget screen) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          latestReadingProvider.overrideWith(
            (ref) => Stream.value(readings.first),
          ),
          sensorHistoryProvider.overrideWith((ref) async => readings),
          archiveHistoryProvider.overrideWith((ref) async => readings),
          researchCollectionProvider.overrideWith(
            (ref) async => ResearchSchedule.organize(readings),
          ),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          pendingSyncCountProvider.overrideWith((ref) async => 3),
          currentTankNameProvider.overrideWithValue('Tank 01'),
          currentTankIdProvider.overrideWithValue('tank_001'),
        ],
        child: MaterialApp(
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
            primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
              fontFamily: 'Roboto',
            ),
          ),
          home: screen,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final entry in <(String, Widget)>[
    ('monitoring', const TankMonitoringScreen()),
    ('history', const SensorHistoryScreen()),
  ]) {
    testWidgets('${entry.$1} stays overflow-free on a narrow phone', (
      tester,
    ) async {
      await pumpFeature(tester, entry.$2);
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(ListView).first;
      for (var index = 0; index < 3; index++) {
        await tester.drag(scrollable, const Offset(0, -320));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('settings groups stay overflow-free on a narrow phone', (
    tester,
  ) async {
    await pumpFeature(tester, const SettingsScreen());
    expect(tester.takeException(), isNull);

    final list = find.byType(ListView);
    for (var index = 0; index < 6; index++) {
      await tester.drag(list, const Offset(0, -360));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}

Future<void> _loadFlutterFonts() async {
  var directory = File(Platform.resolvedExecutable).parent;
  Directory? fontDirectory;
  while (directory.parent.path != directory.path) {
    final candidate = Directory(
      '${directory.path}${Platform.pathSeparator}bin${Platform.pathSeparator}'
      'cache${Platform.pathSeparator}artifacts${Platform.pathSeparator}'
      'material_fonts',
    );
    if (candidate.existsSync()) {
      fontDirectory = candidate;
      break;
    }
    directory = directory.parent;
  }
  if (fontDirectory == null) {
    throw StateError('Could not locate the Flutter test fonts.');
  }

  Future<ByteData> readFont(String name) async {
    final bytes = await File(
      '${fontDirectory!.path}${Platform.pathSeparator}$name',
    ).readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  final roboto = FontLoader('Roboto')..addFont(readFont('roboto-regular.ttf'));
  final materialIcons = FontLoader('MaterialIcons')
    ..addFont(readFont('materialicons-regular.otf'));
  await Future.wait([roboto.load(), materialIcons.load()]);
}
