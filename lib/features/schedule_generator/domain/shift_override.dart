import 'calendar_date.dart';
import 'shift_day_type.dart';

/// Excepción manual que sustituye a un día del patrón.
///
/// Se identifica por su fecha de calendario (sin hora) y prevalece siempre
/// sobre el cálculo del ciclo. La [note] es opcional y sirve para explicar el
/// motivo (por ejemplo, un turno extra o un permiso).
class ShiftOverride {
  /// Crea una excepción para [date], normalizada a medianoche UTC.
  ShiftOverride({
    required DateTime date,
    required this.type,
    this.note,
  }) : date = normalizeToUtcDate(date);

  /// Fecha del día afectado, normalizada a medianoche UTC.
  final DateTime date;

  /// Tipo de día que sustituye al del patrón.
  final ShiftDayType type;

  /// Motivo opcional de la excepción.
  final String? note;
}
