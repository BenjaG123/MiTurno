import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/scheduled_day.dart';
import 'package:miturno/features/schedule_generator/domain/shift_calculator.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

/// Calculador sin estado compartido por las pruebas.
const calculator = ShiftCalculator();

/// Azúcar para construir fechas de calendario en UTC.
DateTime utc(int year, int month, int day) => DateTime.utc(year, month, day);

/// Extrae los tipos de día de un rango generado.
List<ShiftDayType> typesOf(List<ScheduledDay> days) {
  return days.map((day) => day.type).toList();
}

/// Extrae las fechas `YYYY-MM-DD` de un rango generado.
List<String> datesOf(List<ScheduledDay> days) {
  return days.map((day) => formatCalendarDate(day.date)).toList();
}

void main() {
  group('calendar_date', () {
    test('normalizeToUtcDate descarta la hora y devuelve medianoche UTC', () {
      final normalized = normalizeToUtcDate(DateTime(2024, 1, 6, 23, 30));

      expect(normalized.isUtc, isTrue);
      expect(normalized, utc(2024, 1, 6));
      expect(normalized.hour, 0);
      expect(normalized.minute, 0);
      expect(normalized.second, 0);
      expect(normalized.millisecond, 0);
    });

    test('normalizeToUtcDate conserva el día de calendario de una fecha UTC',
        () {
      final normalized = normalizeToUtcDate(DateTime.utc(2024, 2, 29, 12, 45));

      expect(normalized, utc(2024, 2, 29));
    });

    test('formatCalendarDate rellena mes y día con dos dígitos', () {
      expect(formatCalendarDate(utc(2024, 1, 5)), '2024-01-05');
      expect(formatCalendarDate(utc(2024, 12, 31)), '2024-12-31');
      expect(formatCalendarDate(DateTime(2024, 1, 5, 23, 59)), '2024-01-05');
      expect(formatCalendarDate(utc(999, 1, 1)), '0999-01-01');
    });
  });

  group('ShiftPattern validaciones', () {
    test('workDays debe ser mayor que cero', () {
      expect(
        () => ShiftPattern(
          id: 'invalido',
          name: 'Inválido',
          workDays: 0,
          restDays: 2,
          anchorDate: utc(2024, 1, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => ShiftPattern(
          id: 'invalido',
          name: 'Inválido',
          workDays: -3,
          restDays: 2,
          anchorDate: utc(2024, 1, 1),
        ),
        throwsArgumentError,
      );
    });

    test('restDays debe ser mayor que cero', () {
      expect(
        () => ShiftPattern(
          id: 'invalido',
          name: 'Inválido',
          workDays: 2,
          restDays: 0,
          anchorDate: utc(2024, 1, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => ShiftPattern(
          id: 'invalido',
          name: 'Inválido',
          workDays: 2,
          restDays: -1,
          anchorDate: utc(2024, 1, 1),
        ),
        throwsArgumentError,
      );
    });

    test('la secuencia de un patrón personalizado no puede estar vacía', () {
      expect(
        () => ShiftPattern.custom(
          id: 'vacio',
          name: 'Vacío',
          workDays: 1,
          restDays: 1,
          anchorDate: utc(2024, 1, 1),
          sequence: const <ShiftDayType>[],
        ),
        throwsArgumentError,
      );
    });

    test('la secuencia guardada es inmutable y no comparte la lista origen',
        () {
      final source = <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.rest,
      ];
      final pattern = ShiftPattern.custom(
        id: 'personalizado',
        name: 'Personalizado',
        workDays: 1,
        restDays: 1,
        anchorDate: utc(2024, 1, 1),
        sequence: source,
      );

      expect(
        () => pattern.sequence!.add(ShiftDayType.work),
        throwsUnsupportedError,
      );
      expect(
        () => pattern.sequence!.removeAt(0),
        throwsUnsupportedError,
      );

      source.add(ShiftDayType.custom);
      expect(pattern.sequence, hasLength(2));
      expect(pattern.cycleLength, 2);
    });

    test('cycleLength y dayTypeAt de los presets', () {
      final seven = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 15),
      );
      final five = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2024, 1, 1),
      );
      final three = ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: utc(2024, 1, 1),
      );

      expect(seven.workDays, 7);
      expect(seven.restDays, 7);
      expect(seven.cycleLength, 14);
      expect(seven.dayTypeAt(0), ShiftDayType.work);
      expect(seven.dayTypeAt(6), ShiftDayType.work);
      expect(seven.dayTypeAt(7), ShiftDayType.rest);
      expect(seven.dayTypeAt(13), ShiftDayType.rest);

      expect(five.workDays, 5);
      expect(five.restDays, 2);
      expect(five.cycleLength, 7);
      expect(five.dayTypeAt(4), ShiftDayType.work);
      expect(five.dayTypeAt(5), ShiftDayType.rest);

      expect(three.workDays, 3);
      expect(three.restDays, 4);
      expect(three.cycleLength, 7);
      expect(three.dayTypeAt(2), ShiftDayType.work);
      expect(three.dayTypeAt(3), ShiftDayType.rest);
    });

    test('el ancla se normaliza a medianoche UTC', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: DateTime(2024, 1, 15, 18, 45),
      );

      expect(pattern.anchorDate, utc(2024, 1, 15));
      expect(pattern.anchorDate.isUtc, isTrue);
    });
  });

  group('ciclos 7x7, 5x2 y 3x4 en los límites del ciclo', () {
    test('7x7: ancla, último trabajo, descansos y primer día del ciclo siguiente',
        () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 15),
      );

      expect(calculator.dayStatusFor(utc(2024, 1, 15), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 21), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 22), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 28), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 29), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2024, 1, 14),
        utc(2024, 1, 29),
        pattern,
      );

      expect(range, hasLength(16));
      expect(typesOf(range), <ShiftDayType>[
        ShiftDayType.rest,
        ...List<ShiftDayType>.filled(7, ShiftDayType.work),
        ...List<ShiftDayType>.filled(7, ShiftDayType.rest),
        ShiftDayType.work,
      ]);
      expect(range.first.date, utc(2024, 1, 14));
      expect(range.last.date, utc(2024, 1, 29));
    });

    test('5x2: 5 días de trabajo, 2 de descanso y reinicio del ciclo', () {
      final pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2024, 1, 1),
      );

      expect(calculator.dayStatusFor(utc(2024, 1, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 5), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 6), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 7), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 8), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2024, 1, 8),
        pattern,
      );

      expect(typesOf(range), <ShiftDayType>[
        ...List<ShiftDayType>.filled(5, ShiftDayType.work),
        ShiftDayType.rest,
        ShiftDayType.rest,
        ShiftDayType.work,
      ]);
    });

    test('3x4: 3 días de trabajo, 4 de descanso y reinicio del ciclo', () {
      final pattern = ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: utc(2024, 1, 1),
      );

      expect(calculator.dayStatusFor(utc(2024, 1, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 3), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 4), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 7), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 8), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2024, 1, 8),
        pattern,
      );

      expect(typesOf(range), <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.rest,
        ShiftDayType.rest,
        ShiftDayType.rest,
        ShiftDayType.rest,
        ShiftDayType.work,
      ]);
    });
  });

  group('fechas anteriores y posteriores al ancla', () {
    test('7x7: fechas previas con diferencias no múltiplas del ciclo', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 15),
      );

      // diff -15 → índice 13 (rest).
      expect(calculator.dayStatusFor(utc(2023, 12, 31), pattern),
          ShiftDayType.rest);
      // diff -1 → índice 13 (rest).
      expect(calculator.dayStatusFor(utc(2024, 1, 14), pattern),
          ShiftDayType.rest);
      // diff -7 → índice 7 (rest).
      expect(calculator.dayStatusFor(utc(2024, 1, 8), pattern),
          ShiftDayType.rest);
      // diff -8 → índice 6 (work).
      expect(calculator.dayStatusFor(utc(2024, 1, 7), pattern),
          ShiftDayType.work);
      // diff -14 → índice 0 (work).
      expect(calculator.dayStatusFor(utc(2024, 1, 1), pattern),
          ShiftDayType.work);
    });

    test('7x7: fechas posteriores lejanas al ancla', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 15),
      );

      expect(calculator.dayStatusFor(utc(2024, 1, 29), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 2, 5), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 2, 12), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2025, 1, 15), pattern),
          ShiftDayType.work);
    });

    test('5x2: fechas previas caen en trabajo y descanso correctos', () {
      final pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2024, 1, 1),
      );

      // diff -1 → índice 6 (rest).
      expect(calculator.dayStatusFor(utc(2023, 12, 31), pattern),
          ShiftDayType.rest);
      // diff -2 → índice 5 (rest).
      expect(calculator.dayStatusFor(utc(2023, 12, 30), pattern),
          ShiftDayType.rest);
      // diff -7 → índice 0 (work).
      expect(calculator.dayStatusFor(utc(2023, 12, 25), pattern),
          ShiftDayType.work);
      // diff -8 → índice 6 (rest).
      expect(calculator.dayStatusFor(utc(2023, 12, 24), pattern),
          ShiftDayType.rest);
      // diff -10 → índice 4 (work).
      expect(calculator.dayStatusFor(utc(2023, 12, 22), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2023, 12, 31),
        utc(2024, 1, 1),
        pattern,
      );
      expect(typesOf(range), <ShiftDayType>[
        ShiftDayType.rest,
        ShiftDayType.work,
      ]);
    });
  });

  group('años bisiestos', () {
    test('3x4 en 2024 cuenta el 29 de febrero', () {
      final pattern = ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: utc(2024, 2, 28),
      );

      expect(calculator.dayStatusFor(utc(2024, 2, 28), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 2, 29), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 3, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 3, 2), pattern),
          ShiftDayType.rest);

      final leapRange = calculator.generateRange(
        utc(2024, 2, 1),
        utc(2024, 3, 1),
        pattern,
      );
      expect(leapRange, hasLength(30));
      expect(leapRange[28].date, utc(2024, 2, 29));
      expect(leapRange[28].type, ShiftDayType.work);

      final commonRange = calculator.generateRange(
        utc(2023, 2, 1),
        utc(2023, 3, 1),
        pattern,
      );
      expect(commonRange, hasLength(29));
    });

    test('5x2 en 2028 cuenta el 29 de febrero', () {
      final pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2028, 2, 28),
      );

      // El ancla ocupa el índice 0 del ciclo: cinco días de trabajo seguidos.
      expect(calculator.dayStatusFor(utc(2028, 2, 28), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2028, 2, 29), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2028, 3, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2028, 3, 2), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2028, 3, 3), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2028, 3, 4), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2028, 3, 5), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2028, 3, 6), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2028, 2, 1),
        utc(2028, 3, 1),
        pattern,
      );
      expect(range, hasLength(30));
      expect(datesOf(range).first, '2028-02-01');
      expect(datesOf(range).last, '2028-03-01');
    });
  });

  group('cambio de año', () {
    test('3x4 cruza del 31 de diciembre al 1 de enero', () {
      final pattern = ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: utc(2024, 12, 30),
      );

      expect(calculator.dayStatusFor(utc(2024, 12, 30), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 12, 31), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2025, 1, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2025, 1, 2), pattern),
          ShiftDayType.rest);

      final range = calculator.generateRange(
        utc(2024, 12, 29),
        utc(2025, 1, 2),
        pattern,
      );
      expect(datesOf(range), <String>[
        '2024-12-29',
        '2024-12-30',
        '2024-12-31',
        '2025-01-01',
        '2025-01-02',
      ]);
      expect(typesOf(range), <ShiftDayType>[
        ShiftDayType.rest,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.rest,
      ]);
    });

    test('5x2 cruza del 31 de diciembre de 2025 al 1 de enero de 2026', () {
      final pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2025, 12, 31),
      );

      expect(calculator.dayStatusFor(utc(2025, 12, 31), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2026, 1, 1), pattern),
          ShiftDayType.work);

      final range = calculator.generateRange(
        utc(2025, 12, 30),
        utc(2026, 1, 2),
        pattern,
      );
      expect(datesOf(range), <String>[
        '2025-12-30',
        '2025-12-31',
        '2026-01-01',
        '2026-01-02',
      ]);
      expect(typesOf(range), <ShiftDayType>[
        ShiftDayType.rest,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.work,
      ]);
    });
  });

  group('rango largo de 24 meses', () {
    test('2024-01-01 a 2025-12-31 con 7x7 produce 731 días consecutivos', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 1),
      );

      final days = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2025, 12, 31),
        pattern,
      );

      expect(days, hasLength(731));
      expect(days.first.date, utc(2024, 1, 1));
      expect(days.last.date, utc(2025, 12, 31));

      var consecutive = true;
      final mismatched = <String>[];
      var workDays = 0;
      var restDays = 0;
      for (var i = 0; i < days.length; i++) {
        final day = days[i];
        if (i > 0 && day.date.difference(days[i - 1].date).inDays != 1) {
          consecutive = false;
        }
        if (day.isOverride) {
          mismatched.add('${formatCalendarDate(day.date)}:override');
        }
        if (day.type != calculator.dayStatusFor(day.date, pattern)) {
          mismatched.add(formatCalendarDate(day.date));
        }
        if (day.type == ShiftDayType.work) {
          workDays++;
        } else if (day.type == ShiftDayType.rest) {
          restDays++;
        }
      }

      expect(consecutive, isTrue);
      expect(mismatched, isEmpty);
      expect(workDays, 367);
      expect(restDays, 364);
    });
  });

  group('excepciones manuales (overrides)', () {
    late ShiftPattern pattern;
    late Map<String, ShiftOverride> overrides;

    setUp(() {
      pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: utc(2024, 1, 1),
      );
      overrides = <String, ShiftOverride>{
        '2024-01-06': ShiftOverride(
          date: utc(2024, 1, 6),
          type: ShiftDayType.work,
          note: 'turno extra',
        ),
        '2024-01-02': ShiftOverride(
          date: utc(2024, 1, 2),
          type: ShiftDayType.rest,
          note: 'permiso',
        ),
      };
    });

    test('dayStatusFor prioriza la excepción sobre el patrón', () {
      expect(
        calculator.dayStatusFor(utc(2024, 1, 6), pattern, overrides: overrides),
        ShiftDayType.work,
      );
      expect(
        calculator.dayStatusFor(utc(2024, 1, 2), pattern, overrides: overrides),
        ShiftDayType.rest,
      );
      // Días sin excepción mantienen el cálculo del patrón.
      expect(
        calculator.dayStatusFor(utc(2024, 1, 3), pattern, overrides: overrides),
        ShiftDayType.work,
      );
      expect(
        calculator.dayStatusFor(utc(2024, 1, 7), pattern, overrides: overrides),
        ShiftDayType.rest,
      );
    });

    test('las claves del mapa usan el formato YYYY-MM-DD', () {
      expect(overrides.keys, containsAll(<String>['2024-01-02', '2024-01-06']));
      expect(formatCalendarDate(utc(2024, 1, 2)), '2024-01-02');
      expect(formatCalendarDate(utc(2024, 1, 6)), '2024-01-06');
    });

    test('generateRange marca isOverride y conserva la nota', () {
      final days = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2024, 1, 8),
        pattern,
        overrides: overrides,
      );

      expect(days, hasLength(8));
      expect(typesOf(days), <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.rest,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.rest,
        ShiftDayType.work,
      ]);

      final extraShift = days[5];
      expect(extraShift.date, utc(2024, 1, 6));
      expect(extraShift.type, ShiftDayType.work);
      expect(extraShift.isOverride, isTrue);
      expect(extraShift.note, 'turno extra');

      final leave = days[1];
      expect(leave.date, utc(2024, 1, 2));
      expect(leave.type, ShiftDayType.rest);
      expect(leave.isOverride, isTrue);
      expect(leave.note, 'permiso');

      for (var i = 0; i < days.length; i++) {
        if (i == 1 || i == 5) {
          continue;
        }
        expect(days[i].isOverride, isFalse);
        expect(days[i].note, isNull);
        expect(
          days[i].type,
          calculator.dayStatusFor(days[i].date, pattern),
        );
      }
    });

    test('la normalización evita desfases por hora o zona horaria', () {
      final lateLocal = DateTime(2024, 1, 6, 23, 30);
      final lateUtc = DateTime.utc(2024, 1, 6, 23, 30);
      final earlyLocal = DateTime(2024, 1, 6, 0, 15);

      expect(formatCalendarDate(lateLocal), '2024-01-06');
      expect(formatCalendarDate(lateUtc), '2024-01-06');
      expect(formatCalendarDate(earlyLocal), '2024-01-06');

      final override = ShiftOverride(
        date: lateLocal,
        type: ShiftDayType.work,
        note: 'turno extra',
      );
      expect(override.date, utc(2024, 1, 6));
      expect(override.date.isUtc, isTrue);

      final normalizedOverrides = <String, ShiftOverride>{
        formatCalendarDate(override.date): override,
      };

      for (final date in <DateTime>[lateLocal, lateUtc, earlyLocal]) {
        expect(
          calculator.dayStatusFor(
            date,
            pattern,
            overrides: normalizedOverrides,
          ),
          ShiftDayType.work,
        );
      }

      // Un rango con horas en los extremos cubre los mismos días de calendario.
      final days = calculator.generateRange(
        DateTime(2024, 1, 1, 22, 30),
        DateTime(2024, 1, 8, 23, 59),
        pattern,
      );
      expect(days, hasLength(8));
      expect(days.first.date, utc(2024, 1, 1));
      expect(days.last.date, utc(2024, 1, 8));
      expect(days.first.date.isUtc, isTrue);
      expect(days.last.date.isUtc, isTrue);
    });
  });

  group('validaciones de rango', () {
    test('generateRange lanza ArgumentError si start es posterior a end', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 1),
      );

      expect(
        () => calculator.generateRange(
          utc(2024, 1, 2),
          utc(2024, 1, 1),
          pattern,
        ),
        throwsArgumentError,
      );
    });

    test('generateRange de un solo día incluye ese día', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: utc(2024, 1, 1),
      );

      final days = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2024, 1, 1),
        pattern,
      );

      expect(days, hasLength(1));
      expect(days.single.date, utc(2024, 1, 1));
      expect(days.single.type, ShiftDayType.work);
      expect(days.single.isOverride, isFalse);
    });
  });

  group('secuencia personalizada', () {
    test('respeta ShiftDayType.custom y el reinicio del ciclo', () {
      final pattern = ShiftPattern.custom(
        id: 'personalizado',
        name: 'Personalizado',
        workDays: 2,
        restDays: 2,
        anchorDate: utc(2024, 1, 1),
        sequence: const <ShiftDayType>[
          ShiftDayType.work,
          ShiftDayType.work,
          ShiftDayType.custom,
          ShiftDayType.rest,
        ],
      );

      expect(pattern.cycleLength, 4);
      expect(pattern.dayTypeAt(2), ShiftDayType.custom);
      expect(calculator.dayStatusFor(utc(2024, 1, 1), pattern),
          ShiftDayType.work);
      expect(calculator.dayStatusFor(utc(2024, 1, 3), pattern),
          ShiftDayType.custom);
      expect(calculator.dayStatusFor(utc(2024, 1, 4), pattern),
          ShiftDayType.rest);
      expect(calculator.dayStatusFor(utc(2024, 1, 5), pattern),
          ShiftDayType.work);

      final days = calculator.generateRange(
        utc(2024, 1, 1),
        utc(2024, 1, 5),
        pattern,
      );

      expect(typesOf(days), <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.custom,
        ShiftDayType.rest,
        ShiftDayType.work,
      ]);
      expect(days.every((day) => !day.isOverride), isTrue);
    });
  });
}
