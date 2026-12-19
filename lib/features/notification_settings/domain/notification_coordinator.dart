import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/notifications/notification_scheduler.dart';
import '../../schedule_generator/domain/calendar_date.dart';
import '../../schedule_generator/domain/shift_override.dart';
import '../../schedule_generator/domain/shift_pattern.dart';
import 'notification_settings.dart';
import 'notification_settings_repository.dart';
import 'shift_notification_planner.dart';

/// Coordina la carga de preferencias y la programación de avisos locales.
///
/// Mantiene el estado observable que consume la interfaz (preferencias,
/// permiso, diagnósticos y último error), serializa las operaciones que tocan
/// el [NotificationScheduler] y evita carreras mediante una cola y un contador
/// de generación: cada petición de reprogramación tiene una versión y las
/// ejecuciones obsoletas se abortan en cuanto detectan que fueron superadas.
///
/// ## Errores
///
/// - [load] nunca lanza: guarda el fallo del repositorio en [loadError] y usa
///   las preferencias por defecto.
/// - [reschedule], [requestPermission] y [refreshPermission] nunca lanzan:
///   registran el fallo en [lastError]. Si la solicitud de permiso falla,
///   [requestPermission] devuelve [NotificationPermissionStatus.denied] y no
///   reprograma nada.
/// - [updateSettings] sí propaga al llamador el error de guardado del
///   repositorio, manteniendo las preferencias anteriores, para que la
///   interfaz pueda informar al usuario.
///
/// Los errores de notificación no deben romper la carga ni el guardado del
/// calendario: por eso el controlador de agenda puede awaitear [reschedule]
/// sin miedo a propagar fallos.
class NotificationCoordinator extends ChangeNotifier {
  /// Crea el coordinador con el repositorio, planificador y reloj indicados.
  ///
  /// [now] permite inyectar un reloj determinista en pruebas; por defecto se
  /// usa [DateTime.now].
  NotificationCoordinator({
    required NotificationSettingsRepository settingsRepository,
    required NotificationScheduler scheduler,
    ShiftNotificationPlanner planner = const ShiftNotificationPlanner(),
    DateTime Function()? now,
  })  : _settingsRepository = settingsRepository,
        _scheduler = scheduler,
        _planner = planner,
        _clock = now ?? DateTime.now;

  final NotificationSettingsRepository _settingsRepository;
  final NotificationScheduler _scheduler;
  final ShiftNotificationPlanner _planner;
  final DateTime Function() _clock;

  NotificationSettings _settings = const NotificationSettings();
  bool _settingsLoaded = false;
  bool _isLoading = false;
  Object? _loadError;
  NotificationPermissionStatus _permission =
      NotificationPermissionStatus.notDetermined;
  NotificationSchedulerDiagnostics? _diagnostics;
  String? _lastError;
  bool _disposed = false;

  bool _hasSnapshot = false;
  ShiftPattern? _patternSnapshot;
  Map<String, ShiftOverride> _overridesSnapshot =
      const <String, ShiftOverride>{};

  int _generation = 0;
  int _pendingReschedules = 0;
  Future<void> _queue = Future<void>.value();
  Future<void> _settingsWriteQueue = Future<void>.value();
  bool _schedulerInitialized = false;

  /// Preferencias actuales; por defecto `const NotificationSettings()`.
  NotificationSettings get settings => _settings;

  /// Indica si hay una carga de preferencias en curso.
  bool get isLoading => _isLoading;

  /// Error de la última carga de preferencias, o `null` si fue correcta.
  Object? get loadError => _loadError;

  /// Último estado de permiso conocido; inicialmente `notDetermined`.
  NotificationPermissionStatus get permission => _permission;

  /// Últimos diagnósticos del planificador, o `null` si aún no se consultaron.
  NotificationSchedulerDiagnostics? get diagnostics => _diagnostics;

  /// Último error de una operación de notificaciones, o `null` si no hubo.
  String? get lastError => _lastError;

  /// Indica si hay alguna reprogramación pendiente o en curso.
  bool get isDispatching => _pendingReschedules > 0;

  /// Carga las preferencias desde el repositorio.
  ///
  /// Un fallo del repositorio se guarda en [loadError] y se usan las
  /// preferencias por defecto. Después inicializa el planificador, consulta el
  /// permiso y los diagnósticos sin lanzar errores y, si ya existe una
  /// instantánea de patrón y excepciones (porque se llamó a [reschedule]),
  /// solicita una reprogramación con ella.
  Future<void> load() async {
    if (_disposed) {
      return;
    }
    _isLoading = true;
    _loadError = null;
    _lastError = null;
    _safeNotify();
    try {
      try {
        final loaded = await _settingsRepository.loadSettings();
        _settings = loaded;
        _loadError = null;
      } catch (error) {
        _settings = const NotificationSettings();
        _loadError = error;
      }
      _settingsLoaded = true;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
    if (_disposed) {
      return;
    }
    await _refreshSchedulerState();
    _safeNotify();
    if (_hasSnapshot) {
      await reschedule(
        pattern: _patternSnapshot,
        overrides: _overridesSnapshot,
      );
    }
  }

  /// Recalcula y reprograma los avisos para [pattern] y [overrides].
  ///
  /// Guarda una instantánea inmutable del mapa y encola la ejecución. Si ya
  /// había una reprogramación anterior en curso o pendiente, la versión nueva
  /// la invalida y la antigua se aborta en cuanto comprueba la generación tras
  /// su siguiente `await`.
  ///
  /// Si las preferencias aún no se cargaron, las carga de forma perezosa desde
  /// el repositorio antes de decidir. La semántica es:
  ///
  /// - Preferencias desactivadas: cancela todos los avisos y no programa.
  /// - Permiso distinto de `granted`: cancela todos los avisos.
  /// - Sin patrón activo: cancela todos los avisos.
  /// - Permiso concedido y patrón presente: planifica con [now] y cancela
  ///   antes de programar la nueva ventana.
  ///
  /// Nunca lanza errores; los guarda en [lastError].
  Future<void> reschedule({
    required ShiftPattern? pattern,
    required Map<String, ShiftOverride> overrides,
  }) {
    if (_disposed) {
      return Future<void>.value();
    }
    final overridesSnapshot = Map<String, ShiftOverride>.unmodifiable(
      Map<String, ShiftOverride>.of(overrides),
    );
    _patternSnapshot = pattern;
    _overridesSnapshot = overridesSnapshot;
    _hasSnapshot = true;
    final version = ++_generation;
    _pendingReschedules++;
    _safeNotify();
    final future = _queue.then(
      (_) => _dispatch(version, pattern, overridesSnapshot),
    );
    _queue = future.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    return future;
  }

  /// Guarda [settings] y reprograma los avisos con la última instantánea.
  ///
  /// Las escrituras se serializan en una cola para que dos cambios rápidos no
  /// se pisen. El estado en memoria solo se actualiza si el guardado tiene
  /// éxito. Si el repositorio falla, se registra el error en [lastError], se
  /// notifica a los oyentes y el error se propaga al llamador conservando las
  /// preferencias anteriores.
  Future<void> updateSettings(NotificationSettings settings) {
    if (_disposed) {
      return Future<void>.value();
    }
    _lastError = null;
    final operation = _settingsWriteQueue.then((_) async {
      if (_disposed) {
        return;
      }
      try {
        await _settingsRepository.saveSettings(settings);
      } catch (error) {
        _lastError = error.toString();
        _safeNotify();
        rethrow;
      }
      _settings = settings;
      _settingsLoaded = true;
      _loadError = null;
      _safeNotify();
      await reschedule(
        pattern: _patternSnapshot,
        overrides: _overridesSnapshot,
      );
    });
    _settingsWriteQueue = operation.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    return operation;
  }

  /// Solicita el permiso de notificaciones y reprograma según el resultado.
  ///
  /// Actualiza [permission], notifica, consulta diagnósticos y reprograma con
  /// la última instantánea. Si el planificador lanza un error, se guarda en
  /// [lastError], se notifica con permiso denegado, no se reprograma y se
  /// devuelve [NotificationPermissionStatus.denied].
  Future<NotificationPermissionStatus> requestPermission() async {
    if (_disposed) {
      return NotificationPermissionStatus.denied;
    }
    _lastError = null;
    NotificationPermissionStatus status;
    var failed = false;
    try {
      await _ensureSchedulerInitialized();
      status = await _scheduler.requestPermission();
    } catch (error) {
      _lastError = error.toString();
      status = NotificationPermissionStatus.denied;
      failed = true;
    }
    _permission = status;
    if (!_disposed) {
      await _updateDiagnosticsSafely();
    }
    if (failed) {
      _permission = NotificationPermissionStatus.denied;
    }
    _safeNotify();
    if (!failed) {
      await reschedule(
        pattern: _patternSnapshot,
        overrides: _overridesSnapshot,
      );
    }
    return status;
  }

  /// Vuelve a consultar el permiso sin mostrar diálogos al usuario.
  ///
  /// Actualiza [permission] y los diagnósticos, y notifica a los oyentes. Los
  /// errores del planificador se guardan en [lastError] sin lanzar.
  Future<void> refreshPermission() async {
    if (_disposed) {
      return;
    }
    _lastError = null;
    try {
      await _ensureSchedulerInitialized();
      _permission = await _scheduler.checkPermission();
    } catch (error) {
      _lastError = error.toString();
    }
    await _updateDiagnosticsSafely();
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Inicializa el planificador una sola vez; si falla, se reintenta después.
  Future<void> _ensureSchedulerInitialized() async {
    if (_schedulerInitialized) {
      return;
    }
    await _scheduler.initialize();
    _schedulerInitialized = true;
  }

  /// Ejecuta una reprogramación concreta y comprueba la generación tras cada
  /// `await` importante para abortar si otra petición más reciente la superó.
  Future<void> _dispatch(
    int version,
    ShiftPattern? pattern,
    Map<String, ShiftOverride> overrides,
  ) async {
    bool isCurrent() => version == _generation && !_disposed;
    try {
      if (!isCurrent()) {
        return;
      }
      _lastError = null;

      await _ensureSchedulerInitialized();
      if (!isCurrent()) {
        return;
      }

      if (!_settingsLoaded) {
        await _loadSettingsLazily();
        if (!isCurrent()) {
          return;
        }
      }

      final settings = _settings;
      if (!settings.enabled) {
        await _scheduler.cancelAll();
        return;
      }

      final permission = await _scheduler.checkPermission();
      if (!isCurrent()) {
        return;
      }
      _permission = permission;
      if (permission != NotificationPermissionStatus.granted) {
        await _scheduler.cancelAll();
        return;
      }

      if (pattern == null) {
        await _scheduler.cancelAll();
        return;
      }

      final now = _clock();
      final today = normalizeToUtcDate(now);
      final planned = _planner.plan(
        pattern: pattern,
        overrides: overrides,
        settings: settings,
        today: today,
        now: now,
      );
      if (!isCurrent()) {
        return;
      }

      await _scheduler.cancelAll();
      if (!isCurrent()) {
        return;
      }

      await _scheduler.scheduleAll(planned);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      if (!_disposed) {
        await _updateDiagnosticsSafely();
      }
      _pendingReschedules--;
      _safeNotify();
    }
  }

  /// Carga perezosa de preferencias durante una reprogramación.
  Future<void> _loadSettingsLazily() async {
    try {
      final loaded = await _settingsRepository.loadSettings();
      _settings = loaded;
      _loadError = null;
    } catch (error) {
      _settings = const NotificationSettings();
      _loadError = error;
    }
    _settingsLoaded = true;
  }

  /// Inicializa el planificador y consulta el permiso sin lanzar errores.
  Future<void> _refreshSchedulerState() async {
    try {
      await _ensureSchedulerInitialized();
      _permission = await _scheduler.checkPermission();
    } catch (error) {
      _lastError = error.toString();
    }
    await _updateDiagnosticsSafely();
  }

  /// Actualiza [diagnostics] y [permission] con el estado del planificador.
  Future<void> _updateDiagnosticsSafely() async {
    try {
      final diagnostics = await _scheduler.diagnostics();
      _diagnostics = diagnostics;
      _permission = diagnostics.permission;
    } catch (error) {
      _lastError = error.toString();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }
}
