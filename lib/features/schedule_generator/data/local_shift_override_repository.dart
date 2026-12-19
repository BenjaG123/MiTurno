import 'dart:convert';

import '../../../core/storage/key_value_store.dart';
import '../domain/calendar_date.dart';
import '../domain/shift_override.dart';
import '../domain/shift_override_repository.dart';
import 'json_validation.dart';
import 'shift_override_dto.dart';

/// Persistencia local de las excepciones manuales sobre un [KeyValueStore].
///
/// El formato almacenado es un sobre JSON versionado cuya clave `data` es un
/// objeto indexado por fecha canónica `YYYY-MM-DD`:
/// `{"schemaVersion":1,"data":{"2024-01-06":{...}}}`.
///
/// El descarte ante datos corruptos es total: si el sobre o cualquiera de sus
/// entradas es inválido (clave no canónica, fecha interna que no coincide con
/// la clave, tipo desconocido, nota no textual, etc.) se descarta el conjunto
/// completo y se devuelve una lista o un mapa vacío, sin conservar las
/// entradas válidas.
///
/// [upsertOverride], [deleteOverride] y [clearRange] hacen
/// lectura-modificación-escritura sobre el almacén; están pensados para uso
/// secuencial y no incluyen control de concurrencia entre escrituras
/// simultáneas.
class LocalShiftOverrideRepository implements ShiftOverrideRepository {
  /// Crea el repositorio sobre [store].
  ///
  /// [storageKey] permite aislar el almacenamiento en pruebas o migraciones.
  LocalShiftOverrideRepository(
    this._store, {
    this.storageKey = defaultStorageKey,
  });

  /// Clave por defecto de las excepciones.
  static const String defaultStorageKey = 'schedule_generator.overrides';

  /// Versión del formato de almacenamiento soportada.
  static const int currentSchemaVersion = 1;

  final KeyValueStore _store;

  /// Clave usada en el [KeyValueStore].
  final String storageKey;

  @override
  Future<List<ShiftOverride>> listOverrides() async {
    final overrides = await _loadOverrides();
    final keys = overrides.keys.toList()..sort();
    return <ShiftOverride>[
      for (final key in keys) overrides[key]!,
    ];
  }

  @override
  Future<void> upsertOverride(ShiftOverride override) async {
    final overrides = await _loadOverrides();
    final key = formatCalendarDate(override.date);
    overrides[key] = ShiftOverride(
      date: override.date,
      type: override.type,
      note: override.note,
    );
    await _writeOverrides(overrides);
  }

  @override
  Future<void> deleteOverride(DateTime date) async {
    final overrides = await _loadOverrides();
    final key = formatCalendarDate(date);
    if (!overrides.containsKey(key)) {
      return;
    }
    overrides.remove(key);
    await _writeOverrides(overrides);
  }

  @override
  Future<void> clearRange(DateTime start, DateTime end) async {
    final startDate = normalizeToUtcDate(start);
    final endDate = normalizeToUtcDate(end);
    if (startDate.isAfter(endDate)) {
      throw ArgumentError.value(
        start,
        'start',
        'La fecha de inicio no puede ser posterior a la fecha de fin',
      );
    }

    final startKey = formatCalendarDate(startDate);
    final endKey = formatCalendarDate(endDate);
    final overrides = await _loadOverrides();
    final keysToRemove = overrides.keys
        .where((key) => key.compareTo(startKey) >= 0 &&
            key.compareTo(endKey) <= 0)
        .toList();
    if (keysToRemove.isEmpty) {
      return;
    }
    for (final key in keysToRemove) {
      overrides.remove(key);
    }
    await _writeOverrides(overrides);
  }

  @override
  Future<void> clearAll() async {
    await _store.remove(storageKey);
  }

  /// Carga y valida el mapa de excepciones almacenado.
  ///
  /// Una clave ausente, `null` o vacía produce un mapa vacío. Ante datos
  /// corruptos o una versión no soportada también devuelve un mapa vacío, sin
  /// propagar [FormatException] ni [ArgumentError]. El descarte es total: si
  /// cualquier entrada es inválida se descarta el conjunto completo. Los
  /// errores del [KeyValueStore] sí se propagan.
  Future<Map<String, ShiftOverride>> _loadOverrides() async {
    final raw = await _store.read(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, ShiftOverride>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      final envelope = requireJsonMap(decoded, 'raíz');
      requireSchemaVersion(envelope, expected: currentSchemaVersion);
      final data = requireJsonMap(envelope['data'], 'data');
      final overrides = <String, ShiftOverride>{};
      for (final entry in data.entries) {
        final key = entry.key;
        final date = requireCalendarDate(key, 'data');
        if (formatCalendarDate(date) != key) {
          throw FormatException(
            'La clave "$key" no es una fecha canónica YYYY-MM-DD',
          );
        }
        final dto = ShiftOverrideDto.fromJson(
          requireJsonMap(entry.value, 'data["$key"]'),
        );
        if (dto.dateKey != key) {
          throw FormatException(
            'La fecha de la entrada "$key" no coincide con su clave',
          );
        }
        overrides[key] = dto.toDomain();
      }
      return overrides;
    } on FormatException {
      return <String, ShiftOverride>{};
    } on ArgumentError {
      return <String, ShiftOverride>{};
    }
  }

  /// Serializa y guarda [overrides] con las claves ordenadas.
  Future<void> _writeOverrides(Map<String, ShiftOverride> overrides) async {
    final keys = overrides.keys.toList()..sort();
    final data = <String, Object?>{};
    for (final key in keys) {
      data[key] = ShiftOverrideDto.fromDomain(overrides[key]!).toJson();
    }
    final envelope = <String, Object?>{
      'schemaVersion': currentSchemaVersion,
      'data': data,
    };
    await _store.write(storageKey, jsonEncode(envelope));
  }
}
