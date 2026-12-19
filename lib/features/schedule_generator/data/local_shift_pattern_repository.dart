import 'dart:convert';

import '../../../core/storage/key_value_store.dart';
import '../domain/shift_pattern.dart';
import '../domain/shift_pattern_repository.dart';
import 'json_validation.dart';
import 'shift_pattern_dto.dart';

/// Persistencia local del patrón de jornadas activo sobre un [KeyValueStore].
///
/// El patrón se guarda como un sobre JSON versionado:
/// `{"schemaVersion":1,"data":{...}}`. Los datos corruptos o de una versión no
/// soportada se tratan como ausencia de patrón, sin propagar errores.
class LocalShiftPatternRepository implements ShiftPatternRepository {
  /// Crea el repositorio sobre [store].
  ///
  /// [storageKey] permite aislar el almacenamiento en pruebas o migraciones.
  LocalShiftPatternRepository(
    this._store, {
    this.storageKey = defaultStorageKey,
  });

  /// Clave por defecto del patrón activo.
  static const String defaultStorageKey =
      'schedule_generator.active_pattern';

  /// Versión del formato de almacenamiento soportada.
  static const int currentSchemaVersion = 1;

  final KeyValueStore _store;

  /// Clave usada en el [KeyValueStore].
  final String storageKey;

  @override
  Future<ShiftPattern?> loadActivePattern() async {
    final raw = await _store.read(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      final envelope = requireJsonMap(decoded, 'raíz');
      requireSchemaVersion(envelope, expected: currentSchemaVersion);
      final data = requireJsonMap(envelope['data'], 'data');
      return ShiftPatternDto.fromJson(data).toDomain();
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  Future<void> saveActivePattern(ShiftPattern pattern) async {
    final dto = ShiftPatternDto.fromDomain(pattern);
    final envelope = <String, Object?>{
      'schemaVersion': currentSchemaVersion,
      'data': dto.toJson(),
    };
    await _store.write(storageKey, jsonEncode(envelope));
  }

  @override
  Future<void> clearActivePattern() async {
    await _store.remove(storageKey);
  }
}
