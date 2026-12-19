import '../domain/calendar_date.dart';
import '../domain/shift_day_type.dart';
import '../domain/shift_override.dart';
import 'json_validation.dart';

/// Representación serializable de un [ShiftOverride].
///
/// La fecha se guarda como `YYYY-MM-DD` y el tipo como el nombre del
/// [ShiftDayType]. La nota es opcional y se omite del JSON cuando es `null`.
class ShiftOverrideDto {
  const ShiftOverrideDto._({
    required this.date,
    required this.type,
    required this.note,
  });

  /// Construye el DTO a partir de una excepción de dominio.
  ///
  /// Normaliza la fecha a medianoche UTC.
  factory ShiftOverrideDto.fromDomain(ShiftOverride override) {
    return ShiftOverrideDto._(
      date: normalizeToUtcDate(override.date),
      type: override.type,
      note: override.note,
    );
  }

  /// Construye el DTO validando el mapa JSON recibido.
  ///
  /// Lanza un [FormatException] si la fecha no es de calendario, si el tipo de
  /// día es desconocido o si la nota no es texto.
  factory ShiftOverrideDto.fromJson(Map<String, Object?> json) {
    return ShiftOverrideDto._(
      date: requireCalendarDate(json['date'], 'date'),
      type: parseShiftDayType(json['type'], 'type'),
      note: optionalJsonString(json, 'note'),
    );
  }

  /// Fecha del día afectado, normalizada a medianoche UTC.
  final DateTime date;

  /// Tipo de día que sustituye al del patrón.
  final ShiftDayType type;

  /// Motivo opcional de la excepción.
  final String? note;

  /// Clave canónica `YYYY-MM-DD` de la fecha.
  String get dateKey => formatCalendarDate(date);

  /// Serializa el DTO a un mapa JSON listo para `jsonEncode`.
  ///
  /// La clave `note` solo se incluye cuando tiene valor.
  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'date': dateKey,
      'type': type.name,
    };
    final currentNote = note;
    if (currentNote != null) {
      json['note'] = currentNote;
    }
    return json;
  }

  /// Reconstruye la excepción de dominio.
  ShiftOverride toDomain() {
    return ShiftOverride(date: date, type: type, note: note);
  }
}
