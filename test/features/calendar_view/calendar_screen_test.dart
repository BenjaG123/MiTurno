import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/app/app_dependencies.dart';
import 'package:miturno/app/miturno_app.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

import '../support/in_memory_repositories.dart';

ShiftPattern _buildSevenBySeven() => ShiftPattern.sevenBySeven(
  id: 'p1',
  name: '7x7',
  anchorDate: DateTime.utc(2026, 12, 1),
);

class _DelayedSavePatternRepository extends InMemoryShiftPatternRepository {
  _DelayedSavePatternRepository({super.activePattern});

  final Completer<void> saveCompleter = Completer<void>();

  @override
  Future<void> saveActivePattern(ShiftPattern pattern) async {
    saveCalls++;
    await saveCompleter.future;
    activePattern = pattern;
  }
}

Future<void> _pumpCalendar(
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
      clock: () => DateTime.utc(2026, 12, 10),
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
  testWidgets('muestra el mes, la vista anual y navega entre años', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository([
      ShiftOverride(
        date: DateTime.utc(2026, 12, 10),
        type: ShiftDayType.work,
        note: 'Turno extra',
      ),
    ]);
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(_textOf(tester, 'month-title'), 'Diciembre de 2026');
    expect(find.byKey(const Key('legend-work')), findsOneWidget);
    expect(find.byKey(const Key('legend-rest')), findsOneWidget);
    expect(find.byKey(const Key('legend-custom')), findsOneWidget);
    expect(find.byKey(const Key('legend-override')), findsOneWidget);
    expect(_textOf(tester, 'legend-work'), 'Trabajo');
    expect(_textOf(tester, 'legend-rest'), 'Descanso');
    expect(_textOf(tester, 'legend-custom'), 'Personalizado');
    expect(_textOf(tester, 'legend-override'), 'Excepción');
    expect(_textOf(tester, 'month-summary-work'), 'Trabajo: 18');
    expect(_textOf(tester, 'month-summary-rest'), 'Descanso: 13');
    expect(_textOf(tester, 'month-summary-custom'), 'Personalizado: 0');
    expect(_textOf(tester, 'month-summary-overrides'), 'Excepciones: 1');
    expect(
      find.byKey(const Key('calendar-day-2026-12-10')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('override-mark-2026-12-10')),
      findsOneWidget,
    );

    await _tapKey(tester, 'previous-month-button');
    expect(_textOf(tester, 'month-title'), 'Noviembre de 2026');
    await _tapKey(tester, 'next-month-button');
    expect(_textOf(tester, 'month-title'), 'Diciembre de 2026');

    await _tapKey(tester, 'toggle-view-button');

    expect(_textOf(tester, 'year-title'), '2026');
    for (var month = 1; month <= 12; month++) {
      expect(
        find.byKey(Key('year-month-$month')),
        findsOneWidget,
        reason: 'Falta la tarjeta del mes $month',
      );
    }
    expect(_textOf(tester, 'year-month-12-overrides'), 'Excep: 1');

    await _tapKey(tester, 'year-previous');
    expect(_textOf(tester, 'year-title'), '2025');
    await _tapKey(tester, 'year-next');
    expect(_textOf(tester, 'year-title'), '2026');
    await _tapKey(tester, 'year-next');
    expect(_textOf(tester, 'year-title'), '2027');

    await _tapKey(tester, 'year-month-3');
    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(_textOf(tester, 'month-title'), 'Marzo de 2027');
  });

  testWidgets('muestra la tarjeta de estado de hoy con el próximo cambio', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(find.byKey(const Key('today-status-card')), findsOneWidget);
    expect(
      _textOf(tester, 'today-status-date'),
      'jueves, 10 de diciembre de 2026',
    );
    expect(_textOf(tester, 'today-status-type'), 'Descanso');
    expect(
      _textOf(tester, 'today-next-change'),
      contains('15 de diciembre de 2026'),
    );
    expect(_textOf(tester, 'today-next-change'), contains('Trabajo'));
    expect(find.byKey(const Key('go-today-button')), findsOneWidget);
  });

  testWidgets('el botón Hoy vuelve al mes del reloj inyectado', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'next-month-button');
    expect(_textOf(tester, 'month-title'), 'Enero de 2027');
    await _tapKey(tester, 'next-month-button');
    expect(_textOf(tester, 'month-title'), 'Febrero de 2027');

    await _tapKey(tester, 'go-today-button');
    expect(_textOf(tester, 'month-title'), 'Diciembre de 2026');

    await _tapKey(tester, 'toggle-view-button');
    expect(_textOf(tester, 'year-title'), '2026');
    await _tapKey(tester, 'year-next');
    expect(_textOf(tester, 'year-title'), '2027');
    await _tapKey(tester, 'year-month-3');
    expect(_textOf(tester, 'month-title'), 'Marzo de 2027');

    await _tapKey(tester, 'go-today-button');
    expect(_textOf(tester, 'month-title'), 'Diciembre de 2026');
  });

  testWidgets('crea y elimina una excepción reflejada en el resumen', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    expect(_textOf(tester, 'month-summary-work'), 'Trabajo: 17');
    expect(_textOf(tester, 'month-summary-rest'), 'Descanso: 14');
    expect(_textOf(tester, 'month-summary-overrides'), 'Excepciones: 0');

    await _tapKey(tester, 'calendar-day-2026-12-03');

    expect(_textOf(tester, 'day-detail-type'), 'Estado: Trabajo');
    expect(_textOf(tester, 'day-detail-origin'), 'Origen: Patrón activo');
    expect(find.byKey(const Key('create-override-button')), findsOneWidget);

    await _tapKey(tester, 'create-override-button');
    await _tapKey(tester, 'override-type-rest');
    await tester.enterText(
      find.byKey(const Key('override-note-field')),
      'Descanso médico',
    );
    await tester.pump();
    await _tapKey(tester, 'save-override-button');

    expect(overrideRepository.overrideCount, 1);
    final saved = overrideRepository.overrideOn(DateTime.utc(2026, 12, 3))!;
    expect(saved.type, ShiftDayType.rest);
    expect(saved.note, 'Descanso médico');

    expect(_textOf(tester, 'month-summary-work'), 'Trabajo: 16');
    expect(_textOf(tester, 'month-summary-rest'), 'Descanso: 15');
    expect(_textOf(tester, 'month-summary-overrides'), 'Excepciones: 1');
    expect(_textOf(tester, 'day-detail-type'), 'Estado: Descanso');
    expect(_textOf(tester, 'day-detail-origin'), 'Origen: Excepción manual');
    expect(_textOf(tester, 'day-detail-note'), 'Nota: Descanso médico');
    expect(find.byKey(const Key('delete-override-button')), findsOneWidget);

    await _tapKey(tester, 'delete-override-button');

    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsOneWidget,
    );
    expect(overrideRepository.overrideCount, 1);
    await _tapKey(tester, 'cancel-delete-override-button');
    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsNothing,
    );
    expect(overrideRepository.overrideCount, 1);

    await _tapKey(tester, 'delete-override-button');
    await _tapKey(tester, 'confirm-delete-override-button');

    expect(overrideRepository.overrideCount, 0);
    expect(overrideRepository.deletedDateKeys, contains('2026-12-03'));
    expect(_textOf(tester, 'month-summary-work'), 'Trabajo: 17');
    expect(_textOf(tester, 'month-summary-rest'), 'Descanso: 14');
    expect(_textOf(tester, 'month-summary-overrides'), 'Excepciones: 0');
    expect(_textOf(tester, 'day-detail-origin'), 'Origen: Patrón activo');
    expect(find.byKey(const Key('create-override-button')), findsOneWidget);
  });

  testWidgets('elimina sin confirmar una excepción sin nota', (tester) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'calendar-day-2026-12-04');
    await _tapKey(tester, 'create-override-button');
    await _tapKey(tester, 'override-type-rest');
    await _tapKey(tester, 'save-override-button');

    final saved = overrideRepository.overrideOn(DateTime.utc(2026, 12, 4))!;
    expect(saved.note, isNull);
    expect(overrideRepository.overrideCount, 1);

    await _tapKey(tester, 'delete-override-button');

    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsNothing,
    );
    expect(overrideRepository.overrideCount, 0);
    expect(overrideRepository.deletedDateKeys, contains('2026-12-04'));
  });

  testWidgets('rellena nota rápida y confirma el borrado solo al aceptar', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'calendar-day-2026-12-05');
    expect(
      find.byKey(const Key('quick-note-permiso')),
      findsNothing,
      reason: 'Las notas rápidas solo deben verse al editar',
    );

    await _tapKey(tester, 'create-override-button');
    for (final key in <String>[
      'quick-note-cambio-turno',
      'quick-note-permiso',
      'quick-note-vacaciones',
      'quick-note-enfermedad',
    ]) {
      expect(
        find.byKey(Key(key)),
        findsOneWidget,
        reason: 'Falta la nota rápida $key',
      );
    }

    await _tapKey(tester, 'quick-note-permiso');
    final noteField = tester.widget<TextField>(
      find.byKey(const Key('override-note-field')),
    );
    expect(noteField.controller!.text, 'Permiso');
    await _tapKey(tester, 'save-override-button');

    expect(
      overrideRepository.overrideOn(DateTime.utc(2026, 12, 5))!.note,
      'Permiso',
    );
    expect(overrideRepository.overrideCount, 1);

    await _tapKey(tester, 'delete-override-button');
    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsOneWidget,
    );
    expect(overrideRepository.overrideCount, 1);

    await _tapKey(tester, 'cancel-delete-override-button');
    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsNothing,
    );
    expect(overrideRepository.overrideCount, 1);

    await _tapKey(tester, 'delete-override-button');
    await _tapKey(tester, 'confirm-delete-override-button');

    expect(
      find.byKey(const Key('confirm-delete-override-dialog')),
      findsNothing,
    );
    expect(overrideRepository.overrideCount, 0);
    expect(overrideRepository.deletedDateKeys, contains('2026-12-05'));
  });

  testWidgets('editar la jornada conserva las excepciones existentes', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository([
      ShiftOverride(
        date: DateTime.utc(2026, 12, 10),
        type: ShiftDayType.work,
        note: 'Turno extra',
      ),
    ]);
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'edit-pattern-button');

    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);
    expect(find.text('Editar jornada'), findsOneWidget);
    expect(find.byKey(const Key('cancel-edit-button')), findsOneWidget);
    final initialChip = tester.widget<ChoiceChip>(
      find.byKey(const Key('preset-7x7')),
    );
    expect(initialChip.selected, isTrue);

    await _tapKey(tester, 'preset-5x2');
    await _tapKey(tester, 'save-pattern-button');

    expect(patternRepository.saveCalls, 1);
    final saved = patternRepository.activePattern!;
    expect(saved.id, 'p1');
    expect(saved.name, '5x2');
    expect(saved.workDays, 5);
    expect(saved.restDays, 2);
    expect(saved.anchorDate, DateTime.utc(2026, 12, 1));

    expect(overrideRepository.overrideCount, 1);
    expect(
      overrideRepository.overrideOn(DateTime.utc(2026, 12, 10))!.note,
      'Turno extra',
    );
    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.text('MiTurno · 5x2'), findsOneWidget);
    expect(_textOf(tester, 'month-summary-overrides'), 'Excepciones: 1');
    expect(
      find.byKey(const Key('override-mark-2026-12-10')),
      findsOneWidget,
    );
    expect(
      formatCalendarDate(DateTime.utc(2026, 12, 10)),
      '2026-12-10',
    );
  });

  testWidgets('cancelar la edición vuelve al calendario sin guardar', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'edit-pattern-button');
    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);

    await _tapKey(tester, 'preset-5x2');
    await _tapKey(tester, 'cancel-edit-button');

    expect(patternRepository.saveCalls, 0);
    expect(patternRepository.activePattern!.name, '7x7');
    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.byKey(const Key('pattern-configurator')), findsNothing);
    expect(find.text('MiTurno · 7x7'), findsOneWidget);
  });

  testWidgets('cancelar durante un guardado diferido no hace doble pop', (
    tester,
  ) async {
    final patternRepository = _DelayedSavePatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final overrideRepository = InMemoryShiftOverrideRepository();
    await _pumpCalendar(
      tester,
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
    );

    await _tapKey(tester, 'edit-pattern-button');
    await _tapKey(tester, 'preset-5x2');

    final saveFinder = find.byKey(const Key('save-pattern-button'));
    await tester.ensureVisible(saveFinder);
    await tester.pumpAndSettle();
    await tester.tap(saveFinder);
    await tester.pump();

    final cancelButton = tester.widget<IconButton>(
      find.byKey(const Key('cancel-edit-button')),
    );
    expect(cancelButton.onPressed, isNull);

    await tester.tap(find.byKey(const Key('cancel-edit-button')));
    await tester.pump();
    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);

    patternRepository.saveCompleter.complete();
    await tester.pumpAndSettle();

    expect(patternRepository.activePattern!.name, '5x2');
    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.byKey(const Key('pattern-configurator')), findsNothing);
    expect(find.text('MiTurno · 5x2'), findsOneWidget);
  });
}
