import 'notification_scheduler.dart';

/// Planificador de notificaciones no-op para entornos sin plugins nativos.
///
/// Todas las operaciones son inertes: no programa avisos ni toca canales de
/// plataforma. Se usa por defecto en pruebas y como implementación de
/// respaldo cuando no se inyecta un planificador real.
class NoopNotificationScheduler implements NotificationScheduler {
  /// Crea un planificador no-op con el [permission] indicado.
  ///
  /// Por defecto el permiso es [NotificationPermissionStatus.granted], de modo
  /// que los flujos que asumen permiso concedido no se bloqueen en pruebas.
  NoopNotificationScheduler({
    this.permission = NotificationPermissionStatus.granted,
  });

  /// Permiso que devuelven [checkPermission] y [requestPermission].
  final NotificationPermissionStatus permission;

  bool _initialized = false;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<NotificationPermissionStatus> checkPermission() async => permission;

  @override
  Future<NotificationPermissionStatus> requestPermission() async => permission;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleAll(List<PlannedNotification> notifications) async {}

  @override
  Future<NotificationSchedulerDiagnostics> diagnostics() async {
    return NotificationSchedulerDiagnostics(
      initialized: _initialized,
      permission: permission,
      scheduledCount: 0,
      platform: 'noop',
    );
  }
}
