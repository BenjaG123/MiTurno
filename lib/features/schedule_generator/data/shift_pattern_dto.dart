import '../domain/calendar_date.dart';
import '../domain/shift_day_type.dart';
import '../domain/shift_pattern.dart';
import 'json_validation.dart';

/// Representación serializable de un [ShiftPattern].
///
/// Traduce el dominio a un mapa JSON validado y viceversa. El ancla se guarda
/// como fecha de calendario `YYYY-MM-DD` y la secuencia, cuando existe, como
/// lista de nombres de [ShiftDayType].
class ShiftPatternDto {
  const ShiftPatternDto._({
    required this.id,
    required this.name,
    required this.workDays,
    required this.restDays,
    required this.anchorDate,
    required this.sequence,
  });

  /// Construye el DTO a partir de un patrón de dominio.
  ///
  /// Normaliza el ancla a medianoche UTC y copia la secuencia como lista
  /// inmutable para no compartir estado con el dominio.
  factory ShiftPatternDto.fromDomain(ShiftPattern pattern) {
    final domainSequence = pattern.sequence;
    return ShiftPatternDto._(
      id: pattern.id,
      name: pattern.name,
      workDays: pattern.workDays,
      restDays: pattern.restDays,
      anchorDate: normalizeToUtcDate(pattern.anchorDate),
      sequence: domainSequence == null
          ? null
          : List<ShiftDayType>.unmodifiable(domainSequence),
    );
  }

  /// Construye el DTO validando el mapa JSON recibido.
  ///
  /// Lanza un [FormatException] si falta un campo obligatorio, si un tipo no
  /// coincide, si [workDays] o [restDays] no son mayores que cero, si la fecha
  /// del ancla no es válida o si la secuencia está vacía o contiene tipos de
  /// día desconocidos.
  factory ShiftPatternDto.fromJson(Map<String, Object?> json) {
    final workDays = requireJsonInt(json, 'workDays');
    if (workDays <= 0) {
      throw const FormatException(
        'El campo "workDays" debe ser mayor que cero',
      );
    }
    final restDays = requireJsonInt(json, 'restDays');
    if (restDays <= 0) {
      throw const FormatException(
        'El campo "restDays" debe ser mayor que cero',
      );
    }

    final rawSequence = json['sequence'];
    List<ShiftDayType>? sequence;
    if (rawSequence != null) {
      final elements = requireJsonList(rawSequence, 'sequence');
      if (elements.isEmpty) {
        throw const FormatException(
          'El campo "sequence" debe contener al menos un día',
        );
      }
      sequence = List<ShiftDayType>.unmodifiable(
        elements.map((element) => parseShiftDayType(element, 'sequence')),
      );
    }

    return ShiftPatternDto._(
      id: requireJsonString(json, 'id'),
      name: requireJsonString(json, 'name'),
      workDays: workDays,
      restDays: restDays,
      anchorDate: requireCalendarDate(json['anchorDate'], 'anchorDate'),
      sequence: sequence,
    );
  }

  /// Identificador estable del patrón.
  final String id;

  /// Nombre legible del patrón.
  final String name;

  /// Días de trabajo dentro del ciclo.
  final int workDays;

  /// Días de descanso dentro del ciclo.
  final int restDays;

  /// Fecha de referencia del ciclo, normalizada a medianoche UTC.
  final DateTime anchorDate;

  /// Secuencia explícita de tipos de día, o `null` si no existe.
  final List<ShiftDayType>? sequence;

  /// Serializa el DTO a un mapa JSON listo para `jsonEncode`.
  Map<String, Object?> toJson() {
    final currentSequence = sequence;
    return <String, Object?>{
      'id': id,
      'name': name,
      'workDays': workDays,
      'restDays': restDays,
      'anchorDate': formatCalendarDate(anchorDate),
      'sequence': currentSequence
          ?.map((type) => type.name)
          .toList(growable: false),
    };
  }

  /// Reconstruye el patrón de dominio.
  ShiftPattern toDomain() {
    return ShiftPattern(
      id: id,
      name: name,
      workDays: workDays,
      restDays: restDays,
      anchorDate: anchorDate,
      sequence: sequence,
    );
  }
}
