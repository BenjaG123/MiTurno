import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/motivational_quotes.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/domain/shift_notification_planner.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

final DateTime _today = DateTime.utc(2026, 12, 1);
const String _start = '💪';
const String _midpoint = '🍊';
const String _descent = '🏁';
const String _end = '🎉';
const String _ascent = '⏰';

const NotificationSettings _milestoneSettings = NotificationSettings(
  enabled: true,
  notifyWorkEve: false,
  notifyRestStart: false,
  notifyMotivationalQuotes: false,
  reminderHour: 20,
);

const NotificationSettings _quoteSettings = NotificationSettings(
  enabled: true,
  notifyWorkEve: false,
  notifyRestStart: false,
  notifyMotivationalQuotes: true,
);

ShiftPattern _pattern(int work, int rest) => ShiftPattern(
      id: '${work}x$rest',
      name: '${work}x$rest',
      workDays: work,
      restDays: rest,
      anchorDate: _today,
    );

ShiftNotificationPlanner _milestonePlanner(int window) =>
    ShiftNotificationPlanner(
      windowDays: window,
      includeCycleMilestones: true,
    );

List<PlannedNotification> _plan(
  ShiftNotificationPlanner planner,
  ShiftPattern pattern, {
  Map<String, ShiftOverride> overrides = const <String, ShiftOverride>{},
  NotificationSettings settings = _milestoneSettings,
}) {
  return planner.plan(
    pattern: pattern,
    overrides: overrides,
    settings: settings,
    today: _today,
  );
}

PlannedNotification? _onDay(List<PlannedNotification> planned, int day) {
  for (final notification in planned) {
    if (notification.scheduledAt.year == 2026 &&
        notification.scheduledAt.month == 12 &&
        notification.scheduledAt.day == day) {
      return notification;
    }
  }
  return null;
}

void _expectNoDuplicateIds(List<PlannedNotification> planned) {
  final ids = <int>{};
  for (final notification in planned) {
    expect(ids.add(notification.id), isTrue,
        reason: 'ID duplicado: ${notification.id}');
  }
}

void main() {
  group('hitos del ciclo minero en ciclos largos', () {
    test('14x14 genera los cinco hitos exactos respetando el orden', () {
      final planned = _plan(_milestonePlanner(27), _pattern(14, 14));

      expect(planned, hasLength(5));
      _expectNoDuplicateIds(planned);
      expect(_onDay(planned, 1)!.body, startsWith(_start));
      expect(_onDay(planned, 7)!.body, startsWith(_midpoint));
      expect(_onDay(planned, 12)!.body, startsWith(_descent));
      expect(_onDay(planned, 14)!.body, startsWith(_end));
      expect(_onDay(planned, 27)!.body, startsWith(_ascent));
      expect(_onDay(planned, 1)!.body,
          '💪 ¡Comienza un nuevo turno! Mucho ánimo, energía y éxito en este '
          'nuevo ciclo. ¡Vamos con todo!');
      expect(_onDay(planned, 7)!.body,
          '🍊 ¡Se partió la naranja! Ya estamos en la mitad del turno. '
          '¡Ánimo, que cada día falta menos!');
      expect(_onDay(planned, 12)!.body,
          '🏁 ¡Ya se acerca la bajada! ¿Tienes todo coordinado para cerrar tu '
          'turno y regresar tranquilo a casa?');
      expect(_onDay(planned, 14)!.body,
          '🎉 ¡Al fin llegó el último día! Mucho ánimo para cerrar este turno. '
          '¡Pronto toca disfrutar el descanso junto a tu familia y amigos!');
      expect(_onDay(planned, 27)!.body,
          '⏰ ¡Se acerca un nuevo turno! Recuerda organizar tus cosas, '
          'preparar tu equipaje y descansar. ¡Que tengas una excelente subida!');
    });

    test('7x7 reparte los cinco hitos en cada bloque de trabajo', () {
      final planned = _plan(_milestonePlanner(28), _pattern(7, 7));

      expect(planned, hasLength(11));
      _expectNoDuplicateIds(planned);
      expect(_onDay(planned, 1)!.body, startsWith(_start));
      expect(_onDay(planned, 3)!.body, startsWith(_midpoint));
      expect(_onDay(planned, 5)!.body, startsWith(_descent));
      expect(_onDay(planned, 7)!.body, startsWith(_end));
      expect(_onDay(planned, 13)!.body, startsWith(_ascent));
      expect(_onDay(planned, 15)!.body, startsWith(_start));
      expect(_onDay(planned, 17)!.body, startsWith(_midpoint));
      expect(_onDay(planned, 19)!.body, startsWith(_descent));
      expect(_onDay(planned, 21)!.body, startsWith(_end));
      expect(_onDay(planned, 27)!.body, startsWith(_ascent));
      expect(_onDay(planned, 29)!.body, startsWith(_start));
    });
  });

  group('prioridad en ciclos cortos', () {
    test('4x4 emite un solo hito por día y suprime la mitad', () {
      final planned = _plan(_milestonePlanner(14), _pattern(4, 4));

      _expectNoDuplicateIds(planned);
      expect(
        planned.any((n) => n.body.startsWith(_midpoint)),
        isFalse,
        reason: 'la mitad no debe duplicar otro hito en un bloque corto',
      );
      expect(_onDay(planned, 1)!.body, startsWith(_start));
      expect(_onDay(planned, 2)!.body, startsWith(_descent));
      expect(_onDay(planned, 4)!.body, startsWith(_end));
      expect(_onDay(planned, 7)!.body, startsWith(_ascent));
      expect(_onDay(planned, 9)!.body, startsWith(_start));
      expect(_onDay(planned, 10)!.body, startsWith(_descent));
      expect(_onDay(planned, 12)!.body, startsWith(_end));
      expect(_onDay(planned, 15)!.body, startsWith(_ascent));
    });

    test('4x3 (administrativo) aplica la misma precedencia', () {
      final planned = _plan(_milestonePlanner(14), _pattern(4, 3));

      _expectNoDuplicateIds(planned);
      expect(
        planned.any((n) => n.body.startsWith(_midpoint)),
        isFalse,
        reason: 'la mitad no debe duplicar otro hito en un bloque corto',
      );
      expect(_onDay(planned, 2)!.body, startsWith(_descent));
      expect(_onDay(planned, 4)!.body, startsWith(_end));
      expect(_onDay(planned, 6)!.body, startsWith(_ascent));
      expect(_onDay(planned, 8)!.body, startsWith(_start));
    });
  });

  group('excepciones del calendario', () {
    test('un override mueve el inicio y el último día del bloque', () {
      final overrides = <String, ShiftOverride>{
        '2026-12-01': ShiftOverride(
          date: DateTime.utc(2026, 12, 1),
          type: ShiftDayType.rest,
        ),
        '2026-12-07': ShiftOverride(
          date: DateTime.utc(2026, 12, 7),
          type: ShiftDayType.rest,
        ),
      };

      final planned = _plan(
        _milestonePlanner(14),
        _pattern(7, 7),
        overrides: overrides,
      );

      _expectNoDuplicateIds(planned);
      expect(_onDay(planned, 1), isNull);
      expect(_onDay(planned, 2)!.body, startsWith(_start));
      expect(_onDay(planned, 3)!.body, startsWith(_midpoint));
      expect(_onDay(planned, 4)!.body, startsWith(_descent));
      expect(_onDay(planned, 6)!.body, startsWith(_end));
      expect(_onDay(planned, 13)!.body, startsWith(_ascent));
    });

    test('un override convierte un día de descanso en inicio de turno', () {
      final overrides = <String, ShiftOverride>{
        '2026-12-09': ShiftOverride(
          date: DateTime.utc(2026, 12, 9),
          type: ShiftDayType.work,
        ),
      };

      final planned = _plan(
        _milestonePlanner(14),
        _pattern(7, 7),
        overrides: overrides,
      );

      expect(_onDay(planned, 9)!.body, startsWith(_start));
    });
  });

  group('frases motivacionales', () {
    test('Random con semilla fija una secuencia repetible', () {
      final first = ShiftNotificationPlanner(
        windowDays: 6,
        includeMotivationalQuotes: true,
        quoteRandom: Random(11),
      );
      final second = ShiftNotificationPlanner(
        windowDays: 6,
        includeMotivationalQuotes: true,
        quoteRandom: Random(11),
      );

      final firstPlanned = _plan(first, _pattern(7, 7), settings: _quoteSettings);
      final secondPlanned =
          _plan(second, _pattern(7, 7), settings: _quoteSettings);

      expect(firstPlanned, hasLength(7));
      expect(
        firstPlanned.map((n) => n.body).toList(),
        secondPlanned.map((n) => n.body).toList(),
      );
      expect(
        firstPlanned.every((n) => motivationalQuotes.contains(n.body)),
        isTrue,
      );
      expect(
        firstPlanned.map((n) => n.payload).toList(),
        List<String>.generate(
          7,
          (index) => 'quote:2026-12-${(index + 1).toString().padLeft(2, '0')}',
        ),
      );
    });

    test('los días con hito no reciben frase cuando ambas opciones están activas',
        () {
      final planner = ShiftNotificationPlanner(
        windowDays: 7,
        includeCycleMilestones: true,
        includeMotivationalQuotes: true,
        quoteRandom: Random(3),
      );

      final planned = _plan(planner, _pattern(7, 7), settings: _quoteSettings);

      expect(planned, hasLength(7));
      expect(
        planned
            .where((n) => n.payload!.startsWith('milestone:'))
            .map((n) => n.scheduledAt.day)
            .toList(),
        <int>[1, 3, 5, 7],
      );
      expect(
        planned
            .where((n) => n.payload!.startsWith('quote:'))
            .map((n) => n.scheduledAt.day)
            .toList(),
        <int>[2, 4, 6],
      );
    });
  });

  test('muteOnRestDays suprime también el aviso de regreso al turno', () {
    const muted = NotificationSettings(
      enabled: true,
      notifyWorkEve: false,
      notifyRestStart: false,
      notifyMotivationalQuotes: false,
      muteOnRestDays: true,
    );

    final planned = _plan(
      _milestonePlanner(30),
      _pattern(14, 14),
      settings: muted,
    );

    expect(planned.any((n) => n.body.startsWith(_ascent)), isFalse);
    expect(planned.any((n) => n.body.startsWith(_end)), isTrue);
  });
}
