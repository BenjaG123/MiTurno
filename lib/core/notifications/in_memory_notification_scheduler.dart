import 'notification_scheduler.dart';

/// Planificador en memoria para pruebas.
///
/// Registra el historial de ventanas programadas, cuenta las llamadas a cada
/// operación y permite simular permisos, hooks asíncronos y errores. No usa
/// plugins ni estado global.
class InMemoryNotificationScheduler implements NotificationScheduler {
  /// Crea el planificador con el comportamiento inicial indicado.
  InMemoryNotificationScheduler({
    this.permission = NotificationPermissionStatus.granted,
    this.requestResult,
    this.beforeSchedule,
    this.initializeError,
    this.cancelError,
    this.scheduleError,
  });

  /// Permiso actual devuelto por [checkPermission].
  NotificationPermissionStatus permission;

  /// Resultado opcional devuelto por [requestPermission].
  ///
  /// Si es `null`, se devuelve [permission] sin cambios. Si se proporciona,
  /// también se actualiza [permission] con ese valor.
  NotificationPermissionStatus? requestResult;

  /// Hook asíncrono opcional que se ejecuta antes de registrar una ventana en
  /// [scheduleHistory].
  ///
  /// Permite pausar una programación con un `Completer` para probar carreras.
  Future<void> Function(List<PlannedNotification> notifications)?
      beforeSchedule;

  /// Error opcional lanzado por [initialize].
  Object? initializeError;

  /// Error opcional lanzado por [cancelAll].
  Object? cancelError;

  /// Error opcional lanzado por [scheduleAll].
  Object? scheduleError;

  /// Número de llamadas a [initialize].
  int initializeCalls = 0;

  /// Número de llamadas a [checkPermission].
  int checkPermissionCalls = 0;

  /// Número de llamadas a [requestPermission].
  int requestPermissionCalls = 0;

  /// Número de llamadas a [cancelAll].
  int cancelAllCalls = 0;

  /// Número de llamadas a [scheduleAll].
  int scheduleAllCalls = 0;

  /// Historial de ventanas programadas correctamente.
  ///
  /// Cada entrada es la lista inmutable recibida por [scheduleAll]. [cancelAll]
  /// limpia el historial para que [scheduled] quede vacío.
  final List<List<PlannedNotification>> scheduleHistory =
      <List<PlannedNotification>>[];

  bool _initialized = false;
  String? _lastError;

  /// Última ventana programada, o lista vacía si no hay ninguna.
  List<PlannedNotification> get scheduled => scheduleHistory.isEmpty
      ? const <PlannedNotification>[]
      : scheduleHistory.last;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    final error = initializeError;
    if (error != null) {
      _lastError = error.toString();
      throw error;
    }
    _initialized = true;
  }

  @override
  Future<NotificationPermissionStatus> checkPermission() async {
    checkPermissionCalls++;
    return permission;
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    requestPermissionCalls++;
    final result = requestResult ?? permission;
    permission = result;
    return result;
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    final error = cancelError;
    if (error != null) {
      _lastError = error.toString();
      throw error;
    }
    scheduleHistory.clear();
  }

  @override
  Future<void> scheduleAll(List<PlannedNotification> notifications) async {
    scheduleAllCalls++;
    final error = scheduleError;
    if (error != null) {
      _lastError = error.toString();
      throw error;
    }
    final hook = beforeSchedule;
    if (hook != null) {
      await hook(notifications);
    }
    scheduleHistory.add(List<PlannedNotification>.unmodifiable(notifications));
  }

  @override
  Future<NotificationSchedulerDiagnostics> diagnostics() async {
    return NotificationSchedulerDiagnostics(
      initialized: _initialized,
      permission: permission,
      scheduledCount: scheduled.length,
      platform: 'in-memory',
      lastError: _lastError,
    );
  }
}
