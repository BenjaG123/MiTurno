import 'calendar_date.dart';
import 'scheduled_day.dart';
import 'shift_day_type.dart';
import 'shift_override.dart';
import 'shift_pattern.dart';

/// Motor determinista de cálculo de jornadas.
///
/// Dado un [ShiftPattern] y, opcionalmente, un mapa de [ShiftOverride], calcula
/// el tipo de día de una fecha o genera el calendario completo de un rango.
/// Las excepciones se indexan por la clave `YYYY-MM-DD` que produce
/// [formatCalendarDate] y siempre tienen prioridad sobre el patrón.
class ShiftCalculator {
  /// Crea un calculador sin estado.
  const ShiftCalculator();

  /// Devuelve el tipo de día de [date] según [pattern].
  ///
  /// Si [overrides] contiene una entrada para la fecha normalizada, se
  /// devuelve su tipo. En caso contrario se calcula la posición dentro del
  /// ciclo con módulo euclidiano, de modo que el resultado es correcto también
  /// para fechas anteriores a [ShiftPattern.anchorDate].
  ShiftDayType dayStatusFor(
    DateTime date,
    ShiftPattern pattern, {
    Map<String, ShiftOverride>? overrides,
  }) {
    final normalized = normalizeToUtcDate(date);
    final override = overrides?[formatCalendarDate(normalized)];
    if (override != null) {
      return override.type;
    }

    final diffDays = normalized.difference(pattern.anchorDate).inDays;
    final cycleLength = pattern.cycleLength;
    final cycleIndex = ((diffDays % cycleLength) + cycleLength) % cycleLength;
    return pattern.dayTypeAt(cycleIndex);
  }

  /// Genera los días entre [start] y [end], ambos incluidos.
  ///
  /// Lanza un [ArgumentError] si [start] es posterior a [end]. Cada día se
  /// construye avanzando un día de calendario en UTC, por lo que el resultado
  /// no depende de la zona horaria ni de los cambios de hora.
  List<ScheduledDay> generateRange(
    DateTime start,
    DateTime end,
    ShiftPattern pattern, {
    Map<String, ShiftOverride>? overrides,
  }) {
    final startDate = normalizeToUtcDate(start);
    final endDate = normalizeToUtcDate(end);
    if (startDate.isAfter(endDate)) {
      throw ArgumentError.value(
        start,
        'start',
        'La fecha de inicio no puede ser posterior a la fecha de fin',
      );
    }

    final days = <ScheduledDay>[];
    var current = startDate;
    while (!current.isAfter(endDate)) {
      final override = overrides?[formatCalendarDate(current)];
      if (override != null) {
        days.add(
          ScheduledDay(
            date: current,
            type: override.type,
            isOverride: true,
            note: override.note,
          ),
        );
      } else {
        days.add(
          ScheduledDay(
            date: current,
            type: dayStatusFor(current, pattern),
          ),
        );
      }
      current = DateTime.utc(current.year, current.month, current.day + 1);
    }
    return days;
  }
}
