import 'notification_settings.dart';

/// Contrato de persistencia de las preferencias de notificaciones.
///
/// Es Dart puro: la implementación concreta vive en la capa de datos y decide
/// el formato de almacenamiento.
abstract interface class NotificationSettingsRepository {
  /// Carga las preferencias guardadas.
  ///
  /// Las implementaciones concretas devuelven los valores por defecto cuando
  /// no existe configuración previa o esta es inválida.
  Future<NotificationSettings> loadSettings();

  /// Guarda [settings] reemplazando la configuración anterior.
  Future<void> saveSettings(NotificationSettings settings);
}
