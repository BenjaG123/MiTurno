import 'calendar_date.dart';
import 'shift_day_type.dart';

/// Día concreto de un calendario generado.
///
/// [isOverride] indica si el tipo procede de una excepción manual y [note]
/// conserva el motivo de esa excepción, si lo hubiera.
class ScheduledDay {
  /// Crea un día planificado para [date], normalizada a medianoche UTC.
  ScheduledDay({
    required DateTime date,
    required this.type,
    this.isOverride = false,
    this.note,
  }) : date = normalizeToUtcDate(date);

  /// Fecha del día, normalizada a medianoche UTC.
  final DateTime date;

  /// Tipo de jornada asignado al día.
  final ShiftDayType type;

  /// `true` si el tipo procede de un [ShiftOverride] y no del patrón.
  final bool isOverride;

  /// Motivo opcional de la excepción que fijó el tipo.
  final String? note;
}
