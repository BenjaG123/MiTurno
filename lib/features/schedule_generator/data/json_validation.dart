import '../domain/calendar_date.dart';
import '../domain/shift_day_type.dart';

/// Patrón canónico de fecha de calendario `YYYY-MM-DD`.
final RegExp _calendarDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Valida que [value] sea un objeto JSON con claves de texto.
///
/// Devuelve una copia [Map<String, Object?>] del mapa recibido. Si [value] no
/// es un mapa o contiene claves que no son [String], lanza un
/// [FormatException] indicando [field].
Map<String, Object?> requireJsonMap(Object? value, String field) {
  if (value is! Map<Object?, Object?>) {
    throw FormatException('El campo "$field" debe ser un objeto JSON');
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw FormatException(
        'El campo "$field" contiene una clave que no es texto',
      );
    }
    result[key] = entry.value;
  }
  return result;
}

/// Devuelve el valor de [field] en [json] exigiendo que sea [String].
String requireJsonString(Map<String, Object?> json, String field) {
  final value = json[field];
  if (value is! String) {
    throw FormatException('El campo "$field" debe ser texto');
  }
  return value;
}

/// Devuelve el valor de [field] como texto opcional.
///
/// Un campo ausente o con valor `null` produce `null`. Si está presente con un
/// tipo distinto de [String], lanza un [FormatException].
String? optionalJsonString(Map<String, Object?> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('El campo "$field" debe ser texto o nulo');
  }
  return value;
}

/// Devuelve el valor de [field] en [json] exigiendo que sea un [int].
///
/// Los valores `double` o `String` se rechazan: el formato de almacenamiento
/// solo admite enteros.
int requireJsonInt(Map<String, Object?> json, String field) {
  final value = json[field];
  if (value is! int) {
    throw FormatException('El campo "$field" debe ser un número entero');
  }
  return value;
}

/// Valida que [value] sea una lista JSON y la devuelve como [List<Object?>].
List<Object?> requireJsonList(Object? value, String field) {
  if (value is! List<Object?>) {
    throw FormatException('El campo "$field" debe ser una lista JSON');
  }
  return List<Object?>.unmodifiable(value);
}

/// Convierte [value] en un [ShiftDayType] a partir de su nombre serializado.
///
/// Solo admite `'work'`, `'rest'` y `'custom'`; cualquier otro valor o tipo
/// lanza un [FormatException] que menciona [field].
ShiftDayType parseShiftDayType(Object? value, String field) {
  if (value is! String) {
    throw FormatException('El campo "$field" debe ser texto');
  }
  switch (value) {
    case 'work':
      return ShiftDayType.work;
    case 'rest':
      return ShiftDayType.rest;
    case 'custom':
      return ShiftDayType.custom;
    default:
      throw FormatException(
        'El campo "$field" tiene un tipo de día desconocido: "$value"',
      );
  }
}

/// Convierte [value] en una fecha de calendario normalizada a medianoche UTC.
///
/// Exige el formato exacto `YYYY-MM-DD` y comprueba que la fecha sea real: se
/// reconstruye con [DateTime.utc] y se compara con [formatCalendarDate], de
/// modo que valores imposibles como `2024-02-30` se rechazan.
DateTime requireCalendarDate(Object? value, String field) {
  if (value is! String || !_calendarDatePattern.hasMatch(value)) {
    throw FormatException(
      'El campo "$field" debe ser una fecha con formato YYYY-MM-DD',
    );
  }
  final year = int.parse(value.substring(0, 4));
  final month = int.parse(value.substring(5, 7));
  final day = int.parse(value.substring(8, 10));
  final date = DateTime.utc(year, month, day);
  if (formatCalendarDate(date) != value) {
    throw FormatException(
      'El campo "$field" no es una fecha de calendario válida: "$value"',
    );
  }
  return date;
}

/// Valida la versión del sobre de almacenamiento.
///
/// Exige que [envelope] contenga `schemaVersion` como [int] igual a [expected];
/// cualquier otro valor lanza un [FormatException].
int requireSchemaVersion(
  Map<String, Object?> envelope, {
  required int expected,
}) {
  final version = envelope['schemaVersion'];
  if (version is! int) {
    throw const FormatException(
      'El campo "schemaVersion" debe ser un número entero',
    );
  }
  if (version != expected) {
    throw FormatException(
      'Versión de esquema no soportada: $version '
      '(se esperaba $expected)',
    );
  }
  return version;
}
