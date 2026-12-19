import '../../schedule_generator/domain/scheduled_day.dart';
import '../../schedule_generator/domain/shift_calculator.dart';
import '../../schedule_generator/domain/shift_day_type.dart';
import '../../schedule_generator/domain/shift_override.dart';
import '../../schedule_generator/domain/shift_pattern.dart';

/// Resumen de los días de un mes.
class MonthSummary {
  /// Crea el resumen con los conteos indicados.
  const MonthSummary({
    required this.workDays,
    required this.restDays,
    required this.customDays,
    required this.overrideDays,
  });

  /// Días de trabajo efectivos.
  final int workDays;

  /// Días de descanso efectivos.
  final int restDays;

  /// Días personalizados efectivos.
  final int customDays;

  /// Días cuyo tipo procede de una excepción manual.
  final int overrideDays;

  /// Total de días del mes.
  int get totalDays => workDays + restDays + customDays;
}

/// Rejilla de un mes lista para pintar en un calendario semanal.
class MonthGrid {
  /// Crea la rejilla con sus días y celdas iniciales vacías.
  const MonthGrid({
    required this.year,
    required this.month,
    required this.days,
    required this.leadingEmptyCells,
    required this.summary,
  });

  /// Año del mes representado.
  final int year;

  /// Mes representado, de 1 a 12.
  final int month;

  /// Días del mes en orden ascendente.
  final List<ScheduledDay> days;

  /// Celdas vacías antes del primer día (la semana empieza en lunes).
  final int leadingEmptyCells;

  /// Resumen de conteos del mes.
  final MonthSummary summary;

  /// Número de celdas ocupadas por días más las iniciales vacías.
  int get totalCells => leadingEmptyCells + days.length;

  /// Celdas vacías necesarias para completar la última semana.
  int get trailingEmptyCells => (7 - totalCells % 7) % 7;

  /// Número de semanas necesarias para mostrar el mes.
  int get weekCount => (totalCells + trailingEmptyCells) ~/ 7;

  /// Devuelve el día que ocupa [cellIndex] o `null` si la celda está vacía.
  ScheduledDay? dayAtCell(int cellIndex) {
    final dayIndex = cellIndex - leadingEmptyCells;
    if (dayIndex < 0 || dayIndex >= days.length) {
      return null;
    }
    return days[dayIndex];
  }
}

/// Devuelve el primer día del mes de [date] a medianoche UTC.
DateTime monthStart(DateTime date) => DateTime.utc(date.year, date.month, 1);

/// Suma [months] meses a [date] y devuelve el primer día del mes resultante.
DateTime addMonths(DateTime date, int months) =>
    DateTime.utc(date.year, date.month + months, 1);

/// Construye la rejilla de [month] del [year] para [pattern] y [overrides].
MonthGrid buildMonthGrid({
  required int year,
  required int month,
  required ShiftPattern pattern,
  required Map<String, ShiftOverride> overrides,
  ShiftCalculator calculator = const ShiftCalculator(),
}) {
  final start = DateTime.utc(year, month, 1);
  final end = DateTime.utc(year, month + 1, 0);
  final days = calculator.generateRange(
    start,
    end,
    pattern,
    overrides: overrides,
  );

  var workDays = 0;
  var restDays = 0;
  var customDays = 0;
  var overrideDays = 0;
  for (final day in days) {
    if (day.type == ShiftDayType.work) {
      workDays++;
    } else if (day.type == ShiftDayType.rest) {
      restDays++;
    } else {
      customDays++;
    }
    if (day.isOverride) {
      overrideDays++;
    }
  }

  return MonthGrid(
    year: year,
    month: month,
    days: days,
    leadingEmptyCells: start.weekday - 1,
    summary: MonthSummary(
      workDays: workDays,
      restDays: restDays,
      customDays: customDays,
      overrideDays: overrideDays,
    ),
  );
}
