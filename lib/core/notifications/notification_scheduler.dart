/// Contrato y tipos de valor para la programación de notificaciones locales.
///
/// Este archivo es Dart puro: define el estado de permisos, los avisos
/// planificados, los diagnósticos y la interfaz [NotificationScheduler] que
/// consumen la capa de dominio y el coordinador de notificaciones.
library;

/// Estado del permiso para mostrar notificaciones locales.
enum NotificationPermissionStatus {
  /// El usuario o el sistema permiten mostrar notificaciones.
  granted,

  /// El permiso fue denegado o no se pudo confirmar.
  denied,

  /// Todavía no se ha solicitado ni determinado el permiso.
  notDetermined,
}

/// Aviso local ya calculado, listo para ser programado.
class PlannedNotification {
  /// Crea un aviso inmutable que se mostrará en [scheduledAt].
  const PlannedNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    this.payload,
  });

  /// Identificador estable de la notificación (entero de 32 bits).
  final int id;

  /// Título visible de la notificación.
  final String title;

  /// Cuerpo visible de la notificación.
  final String body;

  /// Hora local de pared (sin zona horaria explícita) en la que debe
  /// mostrarse el aviso.
  ///
  /// Se construye como `DateTime` local con los componentes de calendario
  /// deseados; el planificador real la convierte a un instante UTC explícito
  /// antes de programarla.
  final DateTime scheduledAt;

  /// Carga útil opcional asociada al aviso (por ejemplo `work:2026-12-02`).
  final String? payload;

  @override
  bool operator ==(Object other) {
    return other is PlannedNotification &&
        other.id == id &&
        other.title == title &&
        other.body == body &&
        other.scheduledAt == scheduledAt &&
        other.payload == payload;
  }

  @override
  int get hashCode => Object.hash(id, title, body, scheduledAt, payload);

  @override
  String toString() {
    return 'PlannedNotification(id: $id, title: $title, '
        'scheduledAt: $scheduledAt, payload: $payload)';
  }
}

/// Fotografía del estado observable de un [NotificationScheduler].
///
/// Permite mostrar diagnósticos en la interfaz sin exponer detalles del
/// plugin nativo ni lanzar errores durante su construcción.
class NotificationSchedulerDiagnostics {
  /// Crea una fotografía inmutable con los valores indicados.
  const NotificationSchedulerDiagnostics({
    this.initialized = false,
    this.permission = NotificationPermissionStatus.notDetermined,
    this.scheduledCount,
    this.platform,
    this.lastError,
  });

  /// Indica si el planificador terminó su inicialización.
  final bool initialized;

  /// Último estado de permiso conocido.
  final NotificationPermissionStatus permission;

  /// Número de avisos actualmente programados, si se conoce.
  final int? scheduledCount;

  /// Plataforma activa (`android`, `ios`, `web`, `noop`, `in-memory`, ...).
  final String? platform;

  /// Último error registrado por el planificador, o `null` si no hubo.
  final String? lastError;

  @override
  bool operator ==(Object other) {
    return other is NotificationSchedulerDiagnostics &&
        other.initialized == initialized &&
        other.permission == permission &&
        other.scheduledCount == scheduledCount &&
        other.platform == platform &&
        other.lastError == lastError;
  }

  @override
  int get hashCode => Object.hash(
        initialized,
        permission,
        scheduledCount,
        platform,
        lastError,
      );

  @override
  String toString() {
    return 'NotificationSchedulerDiagnostics(initialized: $initialized, '
        'permission: $permission, scheduledCount: $scheduledCount, '
        'platform: $platform, lastError: $lastError)';
  }
}

/// Contrato de un planificador de notificaciones locales.
///
/// Las implementaciones concretas pueden usar el plugin nativo
/// (`flutter_local_notifications`), ser un no-op o un doble en memoria para
/// pruebas. Todas las operaciones son asíncronas.
abstract interface class NotificationScheduler {
  /// Inicializa el planificador y los recursos nativos necesarios.
  ///
  /// Debe ser idempotente: llamadas repetidas no repiten la inicialización.
  Future<void> initialize();

  /// Consulta el permiso actual sin mostrar diálogos al usuario.
  Future<NotificationPermissionStatus> checkPermission();

  /// Solicita el permiso al usuario y devuelve el estado resultante.
  Future<NotificationPermissionStatus> requestPermission();

  /// Cancela todos los avisos programados y presentados.
  Future<void> cancelAll();

  /// Reemplaza la cola de avisos por [notifications].
  ///
  /// No cancela avisos previos por sí mismo: el coordinador llama a
  /// [cancelAll] antes cuando corresponde.
  Future<void> scheduleAll(List<PlannedNotification> notifications);

  /// Devuelve una fotografía del estado del planificador sin lanzar errores.
  Future<NotificationSchedulerDiagnostics> diagnostics();
}
