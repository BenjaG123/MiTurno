import 'package:flutter/foundation.dart';

import '../../calendar_view/domain/month_schedule.dart';
import '../../notification_settings/domain/notification_coordinator.dart';
import '../domain/calendar_date.dart';
import '../domain/scheduled_day.dart';
import '../domain/shift_calculator.dart';
import '../domain/shift_override.dart';
import '../domain/shift_override_repository.dart';
import '../domain/shift_pattern.dart';
import '../domain/shift_pattern_repository.dart';

/// Controlador de estado de la agenda de turnos.
///
/// Mantiene el patrón activo, las excepciones manuales, el mes visible y la
/// vista mensual o anual. Notifica a sus oyentes tras cada cambio para que la
/// interfaz se reconstruya.
class ScheduleController extends ChangeNotifier {
  /// Crea el controlador con los repositorios y el mes inicial indicados.
  ///
  /// [notifications] es opcional: si se proporciona, el controlador le pide
  /// que reprograme los recordatorios tras cargar la agenda y tras cada cambio
  /// de patrón o de excepciones.
  ScheduleController({
    required ShiftPatternRepository patternRepository,
    required ShiftOverrideRepository overrideRepository,
    ShiftCalculator calculator = const ShiftCalculator(),
    DateTime? initialMonth,
    NotificationCoordinator? notifications,
    DateTime Function() clock = DateTime.now,
  })  : _patternRepository = patternRepository,
        _overrideRepository = overrideRepository,
        _calculator = calculator,
        _notifications = notifications,
        _clock = clock,
        _visibleMonth = monthStart(
          initialMonth == null
              ? normalizeToUtcDate(clock())
              : normalizeToUtcDate(initialMonth),
        );

  final ShiftPatternRepository _patternRepository;
  final ShiftOverrideRepository _overrideRepository;
  final ShiftCalculator _calculator;
  final NotificationCoordinator? _notifications;
  final DateTime Function() _clock;

  bool _isLoading = true;
  Object? _loadError;
  bool _isSaving = false;
  ShiftPattern? _pattern;
  Map<String, ShiftOverride> _overrides = <String, ShiftOverride>{};
  DateTime _visibleMonth;
  bool _yearView = false;
  bool _disposed = false;

  /// Coordinador de notificaciones asociado, o `null` si no se inyectó.
  NotificationCoordinator? get notifications => _notifications;

  /// Indica si se están cargando los datos iniciales.
  bool get isLoading => _isLoading;

  /// Error producido en la última carga, o `null` si fue correcta.
  Object? get loadError => _loadError;

  /// Indica si hay una operación de guardado en curso.
  bool get isSaving => _isSaving;

  /// Patrón activo, o `null` si todavía no hay ninguno configurado.
  ShiftPattern? get pattern => _pattern;

  /// Copia inmutable de las excepciones indexadas por fecha `YYYY-MM-DD`.
  Map<String, ShiftOverride> get overrides =>
      Map<String, ShiftOverride>.unmodifiable(_overrides);

  /// Primer día del mes actualmente visible.
  DateTime get visibleMonth => _visibleMonth;

  /// Indica si la vista anual está activa.
  bool get isYearView => _yearView;

  /// Rejilla del mes visible, o `null` si no hay patrón activo.
  MonthGrid? get visibleMonthGrid {
    final currentPattern = _pattern;
    if (currentPattern == null) {
      return null;
    }
    return buildMonthGrid(
      year: _visibleMonth.year,
      month: _visibleMonth.month,
      pattern: currentPattern,
      overrides: _overrides,
      calculator: _calculator,
    );
  }

  /// Rejillas de los 12 meses del año visible, vacío si no hay patrón.
  List<MonthGrid> get visibleYearMonths {
    final currentPattern = _pattern;
    if (currentPattern == null) {
      return const <MonthGrid>[];
    }
    return <MonthGrid>[
      for (var month = 1; month <= 12; month++)
        buildMonthGrid(
          year: _visibleMonth.year,
          month: month,
          pattern: currentPattern,
          overrides: _overrides,
          calculator: _calculator,
        ),
    ];
  }

  /// Fecha actual normalizada a medianoche UTC según el reloj inyectado.
  DateTime get today => normalizeToUtcDate(_clock());

  /// Estado efectivo de hoy, o `null` si no hay patrón activo.
  ScheduledDay? get todayStatus {
    if (_pattern == null) {
      return null;
    }
    return dayFor(today);
  }

  /// Primer día con un estado efectivo distinto del de hoy, o `null` si no
  /// hay cambio en el horizonte.
  ///
  /// El cálculo cubre 366 días incluyendo hoy y usa [ShiftCalculator.generateRange]
  /// con las excepciones activas, por lo que respeta los cambios manuales
  /// cercanos y coincide con lo que muestra la rejilla.
  ScheduledDay? get nextCycleChange {
    final currentPattern = _pattern;
    if (currentPattern == null) {
      return null;
    }
    final start = today;
    final days = _calculator.generateRange(
      start,
      start.add(const Duration(days: 365)),
      currentPattern,
      overrides: _overrides,
    );
    final todayType = days.first.type;
    for (final day in days.skip(1)) {
      if (day.type != todayType) {
        return day;
      }
    }
    return null;
  }

  /// Carga el patrón activo y las excepciones desde los repositorios.
  Future<void> initialize() async {
    _isLoading = true;
    _loadError = null;
    _safeNotify();
    try {
      final pattern = await _patternRepository.loadActivePattern();
      final overrides = await _overrideRepository.listOverrides();
      _pattern = pattern;
      _overrides = <String, ShiftOverride>{
        for (final override in overrides)
          formatCalendarDate(override.date): override,
      };
      await _rescheduleNotificationsSafely();
    } catch (error) {
      _loadError = error;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Guarda [pattern] como patrón activo.
  ///
  /// Las excepciones existentes asociadas a fechas concretas se conservan y
  /// siguen prevaleciendo sobre el nuevo patrón; el usuario puede editarlas o
  /// eliminarlas desde el detalle diario.
  Future<void> saveActivePattern(ShiftPattern pattern) async {
    _isSaving = true;
    _safeNotify();
    try {
      await _patternRepository.saveActivePattern(pattern);
      _pattern = pattern;
      _yearView = false;
      await _rescheduleNotificationsSafely();
    } finally {
      _isSaving = false;
      _safeNotify();
    }
  }

  /// Inserta o actualiza [override] en el repositorio y en memoria.
  Future<void> upsertOverride(ShiftOverride override) async {
    await _overrideRepository.upsertOverride(override);
    _overrides = <String, ShiftOverride>{
      ..._overrides,
      formatCalendarDate(override.date): override,
    };
    _safeNotify();
    await _rescheduleNotificationsSafely();
  }

  /// Elimina la excepción de [date] del repositorio y de memoria.
  Future<void> deleteOverride(DateTime date) async {
    await _overrideRepository.deleteOverride(date);
    final key = formatCalendarDate(date);
    if (_overrides.containsKey(key)) {
      final updated = Map<String, ShiftOverride>.of(_overrides)..remove(key);
      _overrides = updated;
    }
    _safeNotify();
    await _rescheduleNotificationsSafely();
  }

  /// Devuelve la excepción manual de [date], o `null` si no existe.
  ShiftOverride? overrideFor(DateTime date) =>
      _overrides[formatCalendarDate(date)];

  /// Devuelve el día calculado para [date] con el patrón y excepciones activos.
  ///
  /// Lanza [StateError] si no hay patrón activo.
  ScheduledDay dayFor(DateTime date) {
    final currentPattern = _pattern;
    if (currentPattern == null) {
      throw StateError('No hay un patrón activo configurado');
    }
    final normalized = normalizeToUtcDate(date);
    return _calculator
        .generateRange(
          normalized,
          normalized,
          currentPattern,
          overrides: _overrides,
        )
        .first;
  }

  /// Muestra el mes anterior en la vista mensual.
  void showPreviousMonth() {
    _visibleMonth = addMonths(_visibleMonth, -1);
    _yearView = false;
    _safeNotify();
  }

  /// Muestra el mes siguiente en la vista mensual.
  void showNextMonth() {
    _visibleMonth = addMonths(_visibleMonth, 1);
    _yearView = false;
    _safeNotify();
  }

  /// Muestra el año anterior manteniendo el mes visible.
  void showPreviousYear() {
    _visibleMonth = DateTime.utc(
      _visibleMonth.year - 1,
      _visibleMonth.month,
      1,
    );
    _safeNotify();
  }

  /// Muestra el año siguiente manteniendo el mes visible.
  void showNextYear() {
    _visibleMonth = DateTime.utc(
      _visibleMonth.year + 1,
      _visibleMonth.month,
      1,
    );
    _safeNotify();
  }

  /// Salta a [month] del [year] en la vista mensual.
  void goToMonth(int year, int month) {
    _visibleMonth = DateTime.utc(year, month, 1);
    _yearView = false;
    _safeNotify();
  }

  /// Vuelve al mes que contiene la fecha actual del reloj inyectado.
  void goToToday() => goToMonth(today.year, today.month);

  /// Alterna entre la vista mensual y la anual.
  void toggleYearView() {
    _yearView = !_yearView;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Pide al coordinador que reprograme los avisos sin propagar sus errores.
  ///
  /// El coordinador ya captura sus propios fallos; este `try/catch` es una
  /// salvaguarda para que un problema de notificaciones nunca rompa la carga
  /// ni el guardado de la agenda.
  Future<void> _rescheduleNotificationsSafely() async {
    final notifications = _notifications;
    if (notifications == null) {
      return;
    }
    try {
      await notifications.reschedule(
        pattern: _pattern,
        overrides: _overrides,
      );
    } catch (_) {
      // Intencionadamente ignorado: la agenda sigue funcionando.
    }
  }
}
