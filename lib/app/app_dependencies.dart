import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/notifications/local_notification_scheduler.dart';
import '../core/notifications/noop_notification_scheduler.dart';
import '../core/notifications/notification_scheduler.dart';
import '../core/storage/shared_preferences_key_value_store.dart';
import '../features/notification_settings/data/in_memory_notification_settings_repository.dart';
import '../features/notification_settings/data/local_notification_settings_repository.dart';
import '../features/notification_settings/domain/notification_coordinator.dart';
import '../features/notification_settings/domain/notification_settings_repository.dart';
import '../features/notification_settings/domain/shift_notification_planner.dart';
import '../features/schedule_generator/data/local_shift_override_repository.dart';
import '../features/schedule_generator/data/local_shift_pattern_repository.dart';
import '../features/schedule_generator/domain/shift_calculator.dart';
import '../features/schedule_generator/domain/shift_override_repository.dart';
import '../features/schedule_generator/domain/shift_pattern_repository.dart';

/// Dependencias que la aplicación MiTurno necesita para funcionar.
///
/// Agrupa los repositorios de patrones, excepciones y preferencias de
/// notificaciones, el calculador de jornadas, el planificador de avisos y el
/// coordinador que los conecta. Permite inyectar implementaciones reales o de
/// prueba.
///
/// Si no se inyectan las dependencias de notificaciones, se usan
/// [InMemoryNotificationSettingsRepository] y [NoopNotificationScheduler] para
/// que las pruebas existentes no toquen plugins nativos. Si se inyecta un
/// repositorio o un planificador, el coordinador construido por defecto los
/// usa; si se inyecta directamente un [NotificationCoordinator], se respeta
/// ese coordinador.
class AppDependencies {
  /// Crea las dependencias con los repositorios y el calculador indicados.
  factory AppDependencies({
    required ShiftPatternRepository patternRepository,
    required ShiftOverrideRepository overrideRepository,
    ShiftCalculator calculator = const ShiftCalculator(),
    NotificationSettingsRepository? notificationSettingsRepository,
    NotificationScheduler? notificationScheduler,
    NotificationCoordinator? notificationCoordinator,
  }) {
    final settingsRepository = notificationSettingsRepository ??
        InMemoryNotificationSettingsRepository();
    final scheduler = notificationScheduler ?? NoopNotificationScheduler();
    final coordinator = notificationCoordinator ??
        NotificationCoordinator(
          settingsRepository: settingsRepository,
          scheduler: scheduler,
          planner: const ShiftNotificationPlanner(
            includeCycleMilestones: true,
            includeMotivationalQuotes: true,
          ),
        );
    return AppDependencies._(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      calculator: calculator,
      notificationSettingsRepository: settingsRepository,
      notificationScheduler: scheduler,
      notificationCoordinator: coordinator,
    );
  }

  AppDependencies._({
    required this.patternRepository,
    required this.overrideRepository,
    required this.calculator,
    required this.notificationSettingsRepository,
    required this.notificationScheduler,
    required this.notificationCoordinator,
  });

  /// Compone las dependencias locales sobre `shared_preferences` y el plugin
  /// real de notificaciones locales.
  ///
  /// En Web (`kIsWeb`) no se instancia el plugin nativo, que no soporta esa
  /// plataforma: se usa [NoopNotificationScheduler] para que la aplicación
  /// arranque sin fallar en el navegador.
  factory AppDependencies.local() {
    const store = SharedPreferencesKeyValueStore();
    final notificationSettingsRepository =
        LocalNotificationSettingsRepository(store);
    final notificationScheduler = kIsWeb
        ? NoopNotificationScheduler()
        : LocalNotificationScheduler();
    return AppDependencies._(
      patternRepository: LocalShiftPatternRepository(store),
      overrideRepository: LocalShiftOverrideRepository(store),
      calculator: const ShiftCalculator(),
      notificationSettingsRepository: notificationSettingsRepository,
      notificationScheduler: notificationScheduler,
      notificationCoordinator: NotificationCoordinator(
        settingsRepository: notificationSettingsRepository,
        scheduler: notificationScheduler,
        planner: const ShiftNotificationPlanner(
          includeCycleMilestones: true,
          includeMotivationalQuotes: true,
        ),
      ),
    );
  }

  /// Repositorio del patrón activo.
  final ShiftPatternRepository patternRepository;

  /// Repositorio de excepciones manuales.
  final ShiftOverrideRepository overrideRepository;

  /// Calculador determinista de jornadas.
  final ShiftCalculator calculator;

  /// Repositorio de preferencias de notificaciones.
  final NotificationSettingsRepository notificationSettingsRepository;

  /// Planificador de notificaciones locales.
  final NotificationScheduler notificationScheduler;

  /// Coordinador de preferencias y programación de notificaciones.
  final NotificationCoordinator notificationCoordinator;
}
