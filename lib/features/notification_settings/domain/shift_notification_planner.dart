import 'dart:math';

import '../../../core/notifications/motivational_quotes.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../schedule_generator/domain/calendar_date.dart';
import '../../schedule_generator/domain/shift_calculator.dart';
import '../../schedule_generator/domain/shift_day_type.dart';
import '../../schedule_generator/domain/shift_override.dart';
import '../../schedule_generator/domain/shift_pattern.dart';
import 'mine_cycle_milestones.dart';
import 'notification_settings.dart';

/// Planifica los recordatorios locales a partir de un patrón y sus excepciones.
///
/// Para cada día de notificación `D` de la ventana `[today, today + windowDays]`
/// (ambos inclusive) se calculan el estado de `D` y el de `D + 1 día` con
/// [calculator], pasando [overrides] para que las excepciones manuales
/// prevalezcan sobre el patrón:
///
/// - Si [NotificationSettings.notifyWorkEve] está activo y el día siguiente es
///   de trabajo, emite un aviso de turno en `D` a la hora configurada.
/// - Si [NotificationSettings.notifyRestStart] está activo, el día `D` es de
///   trabajo y el día siguiente es de descanso, emite un aviso de inicio de
///   descanso en `D` a la hora configurada.
/// - Si [NotificationSettings.muteOnRestDays] está activo y el día `D` es de
///   descanso, no se emite ningún aviso ese día.
///
/// Cuando [includeCycleMilestones] es `true`, se añaden además los hitos del
/// ciclo minero calculados sobre la secuencia efectiva (con overrides) y, si
/// [includeMotivationalQuotes] también lo está, una frase motivacional en los
/// días de trabajo sin hito. Ambas opciones están desactivadas por defecto
/// para no alterar el comportamiento previo; la aplicación las habilita al
/// componer el [NotificationCoordinator].
///
/// `scheduledAt` es una hora local de pared construida con [DateTime] local; el
/// planificador concreto se encarga de convertirla a un instante seguro.
class ShiftNotificationPlanner {
  /// Crea un planificador con la ventana y el calculador indicados.
  ///
  /// [windowDays] es el número de días hacia delante desde `today` incluidos
  /// en la ventana de notificación (offset 0..windowDays). [quoteRandom] permite
  /// inyectar un `Random(seed)` para seleccionar frases de forma determinista.
  const ShiftNotificationPlanner({
    this.windowDays = 21,
    this.calculator = const ShiftCalculator(),
    this.includeCycleMilestones = false,
    this.includeMotivationalQuotes = false,
    this.quoteRandom,
  });

  /// Número de días de la ventana de notificación a partir de `today`.
  final int windowDays;

  /// Calculador determinista de jornadas usado para evaluar cada día.
  final ShiftCalculator calculator;

  /// Activa los cinco hitos del ciclo minero.
  final bool includeCycleMilestones;

  /// Activa las frases en días de trabajo sin hito.
  final bool includeMotivationalQuotes;

  /// Generador opcional para la selección determinista de frases en pruebas.
  final Random? quoteRandom;

  /// Genera los avisos planificados para [pattern], [overrides] y [settings].
  ///
  /// Lanza [ArgumentError] si [windowDays] es negativo. Devuelve una lista
  /// inmutable vacía si las notificaciones están desactivadas. Cuando [now] no
  /// es `null`, omite los avisos cuyo `scheduledAt` no sea posterior a [now].
  /// El resultado se ordena por `scheduledAt` ascendente y después por `id`.
  List<PlannedNotification> plan({
    required ShiftPattern pattern,
    required Map<String, ShiftOverride> overrides,
    required NotificationSettings settings,
    required DateTime today,
    DateTime? now,
  }) {
    if (windowDays < 0) {
      throw ArgumentError.value(
        windowDays,
        'windowDays',
        'La ventana de días no puede ser negativa',
      );
    }
    if (!settings.enabled) {
      return const <PlannedNotification>[];
    }

    final startDay = normalizeToUtcDate(today);
    final planned = <PlannedNotification>[];
    final seenIds = <int>{};

    // Se calcula un rango con un día antes y dos después de la ventana para
    // que los hitos de borde se detecten sobre la secuencia efectiva, no sobre
    // los límites artificiales de la ventana.
    final milestones = includeCycleMilestones
        ? computeMineCycleMilestones(
            calculator.generateRange(
              DateTime.utc(startDay.year, startDay.month, startDay.day - 1),
              DateTime.utc(
                startDay.year,
                startDay.month,
                startDay.day + windowDays + 2,
              ),
              pattern,
              overrides: overrides,
            ),
          )
        : const <String, MineCycleMilestone>{};

    final quotePicker = includeMotivationalQuotes &&
            settings.notifyMotivationalQuotes
        ? MotivationalQuotePicker(random: quoteRandom)
        : null;

    for (var offset = 0; offset <= windowDays; offset++) {
      final notificationDay = DateTime.utc(
        startDay.year,
        startDay.month,
        startDay.day + offset,
      );
      final scheduledAt = DateTime(
        notificationDay.year,
        notificationDay.month,
        notificationDay.day,
        settings.reminderHour,
        settings.reminderMinute,
      );
      if (now != null && !scheduledAt.isAfter(now)) {
        continue;
      }

      final tomorrow = DateTime.utc(
        notificationDay.year,
        notificationDay.month,
        notificationDay.day + 1,
      );
      final statusToday = calculator.dayStatusFor(
        notificationDay,
        pattern,
        overrides: overrides,
      );
      final statusTomorrow = calculator.dayStatusFor(
        tomorrow,
        pattern,
        overrides: overrides,
      );

      if (settings.muteOnRestDays && statusToday == ShiftDayType.rest) {
        continue;
      }

      if (settings.notifyWorkEve && statusTomorrow == ShiftDayType.work) {
        final id = _notificationId(notificationDay, 1);
        if (seenIds.add(id)) {
          final tomorrowKey = formatCalendarDate(tomorrow);
          planned.add(
            PlannedNotification(
              id: id,
              title: 'Turno mañana',
              body: 'Mañana $tomorrowKey tienes jornada de trabajo.',
              scheduledAt: scheduledAt,
              payload: 'work:$tomorrowKey',
            ),
          );
        }
      }

      if (settings.notifyRestStart &&
          statusToday == ShiftDayType.work &&
          statusTomorrow == ShiftDayType.rest) {
        final id = _notificationId(notificationDay, 2);
        if (seenIds.add(id)) {
          final tomorrowKey = formatCalendarDate(tomorrow);
          planned.add(
            PlannedNotification(
              id: id,
              title: 'Empieza el descanso',
              body: 'Mañana $tomorrowKey comienza tu descanso.',
              scheduledAt: scheduledAt,
              payload: 'rest:$tomorrowKey',
            ),
          );
        }
      }

      final dayKey = formatCalendarDate(notificationDay);
      final milestone = milestones[dayKey];
      if (milestone != null) {
        final id = _notificationId(notificationDay, milestone.idSuffix);
        if (seenIds.add(id)) {
          planned.add(
            PlannedNotification(
              id: id,
              title: milestone.title,
              body: milestone.message,
              scheduledAt: scheduledAt,
              payload: 'milestone:${milestone.name}:$dayKey',
            ),
          );
        }
      }

      if (quotePicker != null &&
          statusToday == ShiftDayType.work &&
          milestone == null) {
        final id = _notificationId(notificationDay, 8);
        if (seenIds.add(id)) {
          planned.add(
            PlannedNotification(
              id: id,
              title: 'Motivación del día',
              body: quotePicker.next(),
              scheduledAt: scheduledAt,
              payload: 'quote:$dayKey',
            ),
          );
        }
      }
    }

    planned.sort((a, b) {
      final byDate = a.scheduledAt.compareTo(b.scheduledAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
    return List<PlannedNotification>.unmodifiable(planned);
  }

  /// Identificador estable de 32 bits: `(AAAAMMDD) * 10 + sufijo`.
  ///
  /// El sufijo 1 corresponde al aviso de víspera de trabajo, el 2 al de inicio
  /// de descanso, del 3 al 7 a los hitos del ciclo minero y el 8 a la frase
  /// motivacional. Así pueden coexistir el mismo día sin colisionar.
  int _notificationId(DateTime day, int suffix) {
    return (day.year * 10000 + day.month * 100 + day.day) * 10 + suffix;
  }
}
