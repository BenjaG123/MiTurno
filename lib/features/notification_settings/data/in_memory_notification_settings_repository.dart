import '../domain/notification_settings.dart';
import '../domain/notification_settings_repository.dart';

/// Repositorio en memoria de preferencias de notificaciones para pruebas.
///
/// Permite inspeccionar las llamadas realizadas, simular errores de lectura y
/// escritura y pausar una escritura con [beforeSave] para probar carreras.
class InMemoryNotificationSettingsRepository
    implements NotificationSettingsRepository {
  /// Crea el repositorio con las [initialSettings] indicadas.
  InMemoryNotificationSettingsRepository({
    NotificationSettings initialSettings = const NotificationSettings(),
  }) : _settings = initialSettings;

  NotificationSettings _settings;

  /// Últimas preferencias guardadas (o las iniciales si no hubo guardado).
  NotificationSettings get settings => _settings;

  /// Número de llamadas a [loadSettings].
  int loadCalls = 0;

  /// Número de llamadas a [saveSettings].
  int saveCalls = 0;

  /// Error opcional lanzado por [loadSettings].
  Object? loadError;

  /// Error opcional lanzado por [saveSettings].
  Object? saveError;

  /// Hook asíncrono opcional que se ejecuta antes de aplicar una escritura.
  ///
  /// Permite pausar una escritura con un `Completer` para probar carreras.
  Future<void> Function(NotificationSettings settings)? beforeSave;

  @override
  Future<NotificationSettings> loadSettings() async {
    loadCalls++;
    final error = loadError;
    if (error != null) {
      throw error;
    }
    return _settings;
  }

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    saveCalls++;
    final error = saveError;
    if (error != null) {
      throw error;
    }
    final hook = beforeSave;
    if (hook != null) {
      await hook(settings);
    }
    _settings = settings;
  }
}
