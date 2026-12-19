import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/app/app_dependencies.dart';
import 'package:miturno/app/miturno_app.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

import '../../support/in_memory_repositories.dart';

Future<void> _pumpOnboarding(
  WidgetTester tester, {
  required InMemoryShiftPatternRepository patternRepository,
  required InMemoryShiftOverrideRepository overrideRepository,
}) async {
  await tester.pumpWidget(
    MiturnoApp(
      dependencies: AppDependencies(
        patternRepository: patternRepository,
        overrideRepository: overrideRepository,
      ),
      initialMonth: DateTime.utc(2026, 12, 1),
      clock: () => DateTime.utc(2026, 12, 1),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String? _textOf(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<Text>(finder).data;
}

void main() {
  testWidgets('crea el patrón 7x7 desde el onboarding', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);
    expect(find.text('Configura tu jornada'), findsOneWidget);

    await _tapKey(tester, 'preset-7x7');
    await _tapKey(tester, 'save-pattern-button');

    expect(patternRepository.saveCalls, 1);
    final saved = patternRepository.activePattern!;
    expect(saved.id, 'preset-7x7');
    expect(saved.name, '7x7');
    expect(saved.workDays, 7);
    expect(saved.restDays, 7);
    expect(saved.sequence, isNull);
    expect(saved.anchorDate.isUtc, isTrue);
    expect(saved.anchorDate.hour, 0);
    expect(saved.anchorDate.minute, 0);
    expect(saved.anchorDate.second, 0);
    expect(saved.anchorDate.millisecond, 0);
    expect(saved.anchorDate, normalizeToUtcDate(saved.anchorDate));

    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.text('MiTurno · 7x7'), findsOneWidget);
  });

  testWidgets('muestra vista previa de 14 días y la actualiza al cambiar de '
      'preset', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(find.byKey(const Key('pattern-preview')), findsOneWidget);
    for (var day = 1; day <= 14; day++) {
      expect(
        find.byKey(Key('pattern-preview-day-$day')),
        findsOneWidget,
        reason: 'Falta el día $day de la vista previa',
      );
      expect(
        find.byKey(Key('pattern-preview-type-$day')),
        findsOneWidget,
        reason: 'Falta el tipo del día $day de la vista previa',
      );
    }

    void expectTypes(List<String> expected) {
      for (var index = 0; index < expected.length; index++) {
        expect(
          _textOf(tester, 'pattern-preview-type-${index + 1}'),
          expected[index],
          reason: 'El tipo del día ${index + 1} no coincide',
        );
      }
    }

    expectTypes(<String>[
      for (var day = 1; day <= 7; day++) 'Trabajo',
      for (var day = 8; day <= 14; day++) 'Descanso',
    ]);

    await _tapKey(tester, 'preset-5x2');

    expectTypes(<String>[
      for (var day = 1; day <= 5; day++) 'Trabajo',
      'Descanso',
      'Descanso',
      for (var day = 8; day <= 12; day++) 'Trabajo',
      'Descanso',
      'Descanso',
    ]);
    expect(patternRepository.saveCalls, 0);
  });

  const presets = <String, (String label, int work, int rest)>{
    'preset-10x10': ('10x10', 10, 10),
    'preset-14x14': ('14x14', 14, 14),
    'preset-8x6': ('8x6', 8, 6),
    'preset-4x4': ('4x4', 4, 4),
    'preset-4x3': ('4x3 (administrativo)', 4, 3),
  };

  for (final entry in presets.entries) {
    testWidgets('${entry.value.$1} actualiza la vista previa de 14 días', (
      tester,
    ) async {
      final patternRepository = InMemoryShiftPatternRepository();
      final overrideRepository = InMemoryShiftOverrideRepository();
      await _pumpOnboarding(
        tester,
        patternRepository: patternRepository,
        overrideRepository: overrideRepository,
      );

      await _tapKey(tester, entry.key);

      final work = entry.value.$2;
      final rest = entry.value.$3;
      for (var day = 1; day <= 14; day++) {
        final expected =
            (day - 1) % (work + rest) < work ? 'Trabajo' : 'Descanso';
        expect(
          _textOf(tester, 'pattern-preview-type-$day'),
          expected,
          reason: '${entry.key}: tipo del día $day',
        );
      }

      await _tapKey(tester, 'save-pattern-button');
      final saved = patternRepository.activePattern!;
      expect(saved.name, entry.value.$1);
      expect(saved.workDays, work);
      expect(saved.restDays, rest);
      expect(saved.sequence, isNull);
    });
  }

  testWidgets('normaliza la fecha de inicio a medianoche UTC', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    final field = find.byKey(const Key('anchor-date-field'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '2024-02-29');
    await tester.pump();
    await _tapKey(tester, 'save-pattern-button');

    final saved = patternRepository.activePattern!;
    expect(saved.anchorDate, DateTime.utc(2024, 2, 29));
    expect(saved.anchorDate.isUtc, isTrue);
    expect(saved.anchorDate.year, 2024);
    expect(saved.anchorDate.month, 2);
    expect(saved.anchorDate.day, 29);
    expect(saved.anchorDate.hour, 0);
    expect(saved.anchorDate.minute, 0);
    expect(saved.anchorDate.second, 0);
    expect(saved.anchorDate.microsecond, 0);
  });

  testWidgets('rechaza una fecha imposible sin guardar', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    final field = find.byKey(const Key('anchor-date-field'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '2024-02-30');
    await tester.pump();
    await _tapKey(tester, 'save-pattern-button');

    expect(patternRepository.saveCalls, 0);
    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);
    expect(
      find.text('Introduce una fecha válida con formato AAAA-MM-DD'),
      findsOneWidget,
    );
  });

  testWidgets('guarda una secuencia personalizada con modo custom', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'preset-custom');
    await _tapKey(tester, 'custom-mode-sequence');

    final day1 = find.byKey(const Key('sequence-day-1'));
    await tester.ensureVisible(day1);
    await tester.tap(day1);
    await tester.pump();
    await tester.tap(day1);
    await tester.pump();
    expect(find.text('Personalizado'), findsWidgets);

    await _tapKey(tester, 'sequence-add');
    await _tapKey(tester, 'save-pattern-button');

    final saved = patternRepository.activePattern!;
    expect(saved.id, 'custom');
    expect(saved.name, 'Personalizado');
    expect(saved.sequence, isNotNull);
    expect(saved.sequence, contains(ShiftDayType.custom));
    expect(saved.sequence!.length, 3);
    expect(saved.cycleLength, saved.sequence!.length);
  });

  testWidgets('guarda modo personalizado trabajo/descanso con steppers', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'preset-custom');
    expect(find.byKey(const Key('work-days-value')), findsOneWidget);
    expect(find.byKey(const Key('rest-days-value')), findsOneWidget);

    await _tapKey(tester, 'work-days-increment');
    await _tapKey(tester, 'rest-days-increment');
    await _tapKey(tester, 'save-pattern-button');

    final saved = patternRepository.activePattern!;
    expect(saved.id, 'custom');
    expect(saved.name, 'Personalizado');
    expect(saved.workDays, 6);
    expect(saved.restDays, 3);
    expect(saved.sequence, isNull);
    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
  });

  testWidgets('muestra error de carga y reintenta hasta el calendario', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: ShiftPattern.sevenBySeven(
        id: 'p1',
        name: '7x7',
        anchorDate: DateTime.utc(2026, 12, 1),
      ),
      loadError: StateError('fallo de carga'),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(find.byKey(const Key('retry-load-button')), findsOneWidget);
    expect(find.byKey(const Key('calendar-screen')), findsNothing);

    patternRepository.loadError = null;
    await _tapKey(tester, 'retry-load-button');

    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.text('MiTurno · 7x7'), findsOneWidget);
  });

  testWidgets('el selector de fecha abre con fecha fuera de rango', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpOnboarding(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    final field = find.byKey(const Key('anchor-date-field'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '2150-01-01');
    await tester.pump();
    await _tapKey(tester, 'anchor-date-picker-button');

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);

    final dialogElement = tester.element(find.byType(DatePickerDialog));
    Navigator.of(dialogElement).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('anchor-date-picker-button')), findsOneWidget);
  });
}
