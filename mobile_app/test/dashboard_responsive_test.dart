import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/app.dart';
import 'package:mobile_app/core/mqtt/mqtt_service.dart';
import 'package:mobile_app/core/providers/app_providers.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/domain/entities/sensor_reading.dart';
import 'package:mobile_app/features/dashboard/presentation/dashboard_controller.dart';
import 'package:mobile_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:mobile_app/features/dashboard/presentation/widgets/sensor_card.dart';
import 'package:mobile_app/features/sensor_history/presentation/sensor_history_controller.dart';

void main() {
  setUpAll(_loadFlutterFonts);

  final reading = SensorReading(
    uuid: 'responsive-test-reading',
    tankId: 'tank_001',
    temperature: 25.3,
    ph: 7.1,
    turbidity: 16.5,
    waterLevel: 42,
    // Keep the relative-time label stable so the golden does not expire as
    // the real calendar advances.
    recordedAt: DateTime.now().subtract(const Duration(hours: 22)),
  );

  Future<void> pumpDashboard(
    WidgetTester tester, {
    required Size size,
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          latestReadingProvider.overrideWith((ref) => Stream.value(reading)),
          sensorHistoryProvider.overrideWith((ref) async => [reading]),
          mqttStatusProvider.overrideWith(
            (ref) => Stream.value(MqttConnectionStatus.connected),
          ),
          currentTankNameProvider.overrideWithValue('Tank 01'),
        ],
        child: MaterialApp(
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
            primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
              fontFamily: 'Roboto',
            ),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: const DashboardScreen(),
            bottomNavigationBar: IcasBottomNavigationBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final size in <Size>[
    const Size(320, 568),
    const Size(360, 800),
    const Size(430, 932),
  ]) {
    testWidgets('keeps a two-column dashboard at ${size.width.toInt()} dp', (
      tester,
    ) async {
      await pumpDashboard(tester, size: size);

      expect(tester.takeException(), isNull);
      expect(find.byType(SensorCard), findsNWidgets(4));

      final cards = tester.widgetList<SensorCard>(find.byType(SensorCard));
      expect(cards.length, 4);

      final cardFinder = find.byType(SensorCard);
      final rects =
          [
            for (var index = 0; index < 4; index++)
              tester.getRect(cardFinder.at(index)),
          ]..sort((a, b) {
            final vertical = a.top.compareTo(b.top);
            return vertical != 0 ? vertical : a.left.compareTo(b.left);
          });
      final [first, second, third, fourth] = rects;

      expect(first.top, second.top);
      expect(third.top, fourth.top);
      expect(second.left, greaterThan(first.left));
      expect(third.top, greaterThan(first.top));
      expect(first.width, closeTo(second.width, 0.01));
      expect(first.left, greaterThanOrEqualTo(0));
      expect(second.right, lessThanOrEqualTo(size.width));
    });
  }

  testWidgets('remains overflow-free with larger phone text', (tester) async {
    await pumpDashboard(tester, size: const Size(320, 568), textScale: 1.2);

    expect(tester.takeException(), isNull);
    expect(find.byType(SensorCard), findsNWidgets(4));

    final cardFinder = find.byType(SensorCard);
    final rects =
        [
          for (var index = 0; index < 4; index++)
            tester.getRect(cardFinder.at(index)),
        ]..sort((a, b) {
          final vertical = a.top.compareTo(b.top);
          return vertical != 0 ? vertical : a.left.compareTo(b.left);
        });
    expect(rects[0].top, rects[1].top);
  });

  testWidgets('dashboard visual regression at the reference phone size', (
    tester,
  ) async {
    await pumpDashboard(tester, size: const Size(360, 800));

    await expectLater(
      find.byType(Scaffold).first,
      matchesGoldenFile('goldens/dashboard_360x800.png'),
    );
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
