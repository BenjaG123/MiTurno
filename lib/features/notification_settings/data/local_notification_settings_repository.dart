import 'dart:convert';

import '../../../core/storage/key_value_store.dart';
import '../domain/notification_settings.dart';
import '../domain/notification_settings_repository.dart';
import 'notification_settings_dto.dart';

/// Persistencia local de las preferencias de notificaciones sobre un
/// [KeyValueStore].
///
/// Se guarda un sobre JSON versionado:
/// `{"schemaVersion":1,"data":{...}}`. Si la clave no existe, está vacía, el
/// JSON está corrupto, la versión no está soportada o los tipos y rangos son
/// inválidos, [loadSettings] devuelve `const NotificationSettings()` sin
/// propagar errores. Los fallos del propio [KeyValueStore] sí se propagan.
class LocalNotificationSettingsRepository
    implements NotificationSettingsRepository {
  /// Crea el repositorio sobre [store].
  ///
  /// [storageKey] permite aislar el almacenamiento en pruebas o migraciones.
  LocalNotificationSettingsRepository(
    this._store, {
    this.storageKey = defaultStorageKey,
  });

  /// Clave por defecto de las preferencias de notificaciones.
  static const String defaultStorageKey = 'notification_settings.preferences';

  /// Versión del formato de almacenamiento soportada.
  static const int currentSchemaVersion = 1;

  final KeyValueStore _store;

  /// Clave usada en el [KeyValueStore].
  final String storageKey;

  @override
  Future<NotificationSettings> loadSettings() async {
    final raw = await _store.read(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const NotificationSettings();
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        throw const FormatException('La raíz debe ser un objeto JSON');
      }
      final envelope = <String, Object?>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) {
          throw const FormatException(
            'La raíz contiene una clave que no es texto',
          );
        }
        envelope[key] = entry.value;
      }

      final version = envelope['schemaVersion'];
      if (version is! int || version != currentSchemaVersion) {
        throw FormatException(
          'Versión de esquema no soportada: $version',
        );
      }

      final rawData = envelope['data'];
      if (rawData is! Map<Object?, Object?>) {
        throw const FormatException('El campo "data" debe ser un objeto JSON');
      }
      final data = <String, Object?>{};
      for (final entry in rawData.entries) {
        final key = entry.key;
        if (key is! String) {
          throw const FormatException(
            'El campo "data" contiene una clave que no es texto',
          );
        }
        data[key] = entry.value;
      }

      return NotificationSettingsDto.fromJson(data).toDomain();
    } on FormatException {
      return const NotificationSettings();
    } on ArgumentError {
      return const NotificationSettings();
    }
  }

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    final envelope = <String, Object?>{
      'schemaVersion': currentSchemaVersion,
      'data': NotificationSettingsDto.fromDomain(settings).toJson(),
    };
    await _store.write(storageKey, jsonEncode(envelope));
  }
}
