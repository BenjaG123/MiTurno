import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/domain/shift_notification_planner.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

int _expectedId(DateTime day, int suffix) {
  return (day.year * 10000 + day.month * 100 + day.day) * 10 + suffix;
}

void _expectSortedUnique(List<PlannedNotification> planned) {
  final ids = <int>{};
  DateTime? previousDate;
  int? previousId;
  for (final item in planned) {
    final id = item.id;
    final scheduledAt = item.scheduledAt;
    expect(ids.add(id), isTrue, reason: 'id duplicado: $id');
    if (previousDate != null && previousId != null) {
      final comparison = previousDate.compareTo(scheduledAt);
      expect(
        comparison < 0 || (comparison == 0 && previousId <= id),
        isTrue,
        reason: 'orden incorrecto en $previousDate/$previousId -> '
            '$scheduledAt/$id',
      );
    }
    previousDate = scheduledAt;
    previousId = id;
  }
}

void main() {
  final today = DateTime.utc(2026, 12, 1);
  const planner = ShiftNotificationPlanner(windowDays: 13);

  ShiftPattern patternSevenBySeven() => ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: today,
      );

  ShiftPattern patternFiveByTwo() => ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: today,
      );

  ShiftPattern patternThreeByFour() => ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: today,
      );

  const enabledAll = NotificationSettings(
    enabled: true,
    notifyWorkEve: true,
    notifyRestStart: true,
    reminderHour: 20,
    reminderMinute: 30,
  );

  group('patrones', () {
    test('7x7 genera vísperas de trabajo e inicio de descanso ordenados',
        () {
      final planned = const ShiftNotificationPlanner(windowDays: 14).plan(
        pattern: patternSevenBySeven(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(9));
      _expectSortedUnique(planned);
      expect(planned.map((n) => n.id).toSet(), hasLength(planned.length));

      final workEves = planned
          .where((n) => n.title == 'Turno mañana')
          .toList(growable: false);
      expect(workEves, hasLength(8));
      for (final notification in workEves) {
        expect(notification.id % 10, 1);
        expect(notification.payload, startsWith('work:'));
      }

      final restStarts = planned
          .where((n) => n.title == 'Empieza el descanso')
          .toList(growable: false);
      expect(restStarts, hasLength(1));

      final first = planned.first;
      expect(first.id, _expectedId(DateTime.utc(2026, 12, 1), 1));
      expect(first.payload, 'work:2026-12-02');
      expect(first.scheduledAt, DateTime(2026, 12, 1, 20, 30));

      final restStart = restStarts.single;
      expect(restStart.id, _expectedId(DateTime.utc(2026, 12, 7), 2));
      expect(restStart.payload, 'rest:2026-12-08');
      expect(restStart.scheduledAt, DateTime(2026, 12, 7, 20, 30));

      final last = planned.last;
      expect(last.id, _expectedId(DateTime.utc(2026, 12, 15), 1));
      expect(last.payload, 'work:2026-12-16');
      expect(last.scheduledAt, DateTime(2026, 12, 15, 20, 30));
    });

    test('5x2 genera las transiciones esperadas en la ventana', () {
      final planned = planner.plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(12));
      _expectSortedUnique(planned);

      final workEves = planned.where((n) => n.title == 'Turno mañana');
      final restStarts =
          planned.where((n) => n.title == 'Empieza el descanso');
      expect(workEves, hasLength(10));
      expect(restStarts, hasLength(2));

      final restPayloads =
          restStarts.map((n) => n.payload).toList(growable: false);
      expect(restPayloads, <String>[
        'rest:2026-12-06',
        'rest:2026-12-13',
      ]);

      final restStartFirst = restStarts.first;
      expect(
        restStartFirst.id,
        _expectedId(DateTime.utc(2026, 12, 5), 2),
      );
      expect(restStartFirst.scheduledAt, DateTime(2026, 12, 5, 20, 30));

      final payloads =
          planned.map((n) => n.payload).toList(growable: false);
      expect(payloads, contains('work:2026-12-02'));
      expect(payloads, contains('work:2026-12-08'));
      expect(payloads, contains('work:2026-12-15'));
      expect(payloads, isNot(contains('work:2026-12-06')));
      expect(payloads, isNot(contains('work:2026-12-07')));
      expect(payloads, isNot(contains('work:2026-12-14')));
    });

    test('3x4 genera las transiciones esperadas en la ventana', () {
      final planned = planner.plan(
        pattern: patternThreeByFour(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(8));
      _expectSortedUnique(planned);

      final workEves = planned.where((n) => n.title == 'Turno mañana');
      final restStarts =
          planned.where((n) => n.title == 'Empieza el descanso');
      expect(workEves, hasLength(6));
      expect(restStarts, hasLength(2));

      final restPayloads =
          restStarts.map((n) => n.payload).toList(growable: false);
      expect(restPayloads, <String>[
        'rest:2026-12-04',
        'rest:2026-12-11',
      ]);

      final restStartFirst = restStarts.first;
      expect(
        restStartFirst.id,
        _expectedId(DateTime.utc(2026, 12, 3), 2),
      );
      expect(restStartFirst.scheduledAt, DateTime(2026, 12, 3, 20, 30));

      final payloads =
          planned.map((n) => n.payload).toList(growable: false);
      expect(payloads, contains('work:2026-12-02'));
      expect(payloads, contains('work:2026-12-03'));
      expect(payloads, contains('work:2026-12-08'));
      expect(payloads, contains('work:2026-12-15'));
      expect(payloads, isNot(contains('work:2026-12-04')));
      expect(payloads, isNot(contains('work:2026-12-11')));
    });
  });

  group('ventana y hora', () {
    test('windowDays acota la ventana de forma inclusiva desde offset 0', () {
      final shortPlanner = const ShiftNotificationPlanner(windowDays: 3);
      final planned = shortPlanner.plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(4));
      expect(
        planned.map((n) => n.id).toList(growable: false),
        <int>[
          _expectedId(DateTime.utc(2026, 12, 1), 1),
          _expectedId(DateTime.utc(2026, 12, 2), 1),
          _expectedId(DateTime.utc(2026, 12, 3), 1),
          _expectedId(DateTime.utc(2026, 12, 4), 1),
        ],
      );
      expect(
        planned.map((n) => n.payload).toList(growable: false),
        <String>[
          'work:2026-12-02',
          'work:2026-12-03',
          'work:2026-12-04',
          'work:2026-12-05',
        ],
      );
    });

    test('windowDays=0 solo evalúa el día de today', () {
      final planned = const ShiftNotificationPlanner(windowDays: 0).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(1));
      expect(planned.single.id, _expectedId(DateTime.utc(2026, 12, 1), 1));
      expect(planned.single.payload, 'work:2026-12-02');
    });

    test('windowDays=4 incluye el aviso de inicio de descanso del borde', () {
      final planned = const ShiftNotificationPlanner(windowDays: 4).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: enabledAll,
        today: today,
      );

      expect(planned, hasLength(5));
      expect(planned.last.id, _expectedId(DateTime.utc(2026, 12, 5), 2));
      expect(planned.last.payload, 'rest:2026-12-06');
    });

    test('respeta la hora y el minuto configurados', () {
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: false,
        reminderHour: 6,
        reminderMinute: 5,
      );

      final planned = const ShiftNotificationPlanner(windowDays: 0).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: settings,
        today: today,
      );

      expect(planned.single.scheduledAt, DateTime(2026, 12, 1, 6, 5));
    });
  });

  group('filtros y validación', () {
    test('now omite los avisos cuya hora no es posterior', () {
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: false,
        reminderHour: 20,
        reminderMinute: 0,
      );

      final filtered = const ShiftNotificationPlanner(windowDays: 2).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: settings,
        today: today,
        now: DateTime(2026, 12, 2, 20, 0),
      );

      expect(filtered, hasLength(1));
      expect(filtered.single.id, _expectedId(DateTime.utc(2026, 12, 3), 1));
      expect(filtered.single.payload, 'work:2026-12-04');
      expect(filtered.single.scheduledAt, DateTime(2026, 12, 3, 20, 0));

      final allFuture = const ShiftNotificationPlanner(windowDays: 2).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: settings,
        today: today,
        now: DateTime(2026, 12, 1, 19, 59),
      );
      expect(allFuture, hasLength(3));

      final noneFuture = const ShiftNotificationPlanner(windowDays: 2).plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: settings,
        today: today,
        now: DateTime(2026, 12, 3, 20, 0),
      );
      expect(noneFuture, isEmpty);
    });

    test('enabled=false devuelve una lista vacía', () {
      final planned = planner.plan(
        pattern: patternFiveByTwo(),
        overrides: const <String, ShiftOverride>{},
        settings: const NotificationSettings(),
        today: today,
      );

      expect(planned, isEmpty);
    });

    test('windowDays negativo lanza ArgumentError', () {
      const negativePlanner = ShiftNotificationPlanner(windowDays: -1);

      expect(
        () => negativePlanner.plan(
          pattern: patternFiveByTwo(),
          overrides: const <String, ShiftOverride>{},
          settings: enabledAll,
          today: today,
        ),
        throwsArgumentError,
      );
    });

    test('muteOnRestDays silencia los avisos en días de descanso', () {
      const muted = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: true,
        reminderHour: 20,
        reminderMinute: 30,
        muteOnRestDays: true,
      );

      final planned = planner.plan(
        pattern: patternSevenBySeven(),
        overrides: const <String, ShiftOverride>{},
        settings: muted,
        today: today,
      );

      // Sin silencio serían 9 avisos (incluido el del 14 de diciembre, que
      // cae en día de descanso y avisa del turno del 15).
      expect(planned, hasLength(7));
      expect(
        planned.every((n) => n.scheduledAt.day <= 7),
        isTrue,
        reason: 'no debe haber avisos en días de descanso',
      );
      expect(
        planned.map((n) => n.payload),
        contains('rest:2026-12-08'),
      );
      expect(
        planned.map((n) => n.payload),
        isNot(contains('work:2026-12-15')),
      );
    });
  });

  group('overrides', () {
    test('día libre a trabajo dispara aviso de turno', () {
      final overrides = <String, ShiftOverride>{
        formatCalendarDate(DateTime.utc(2026, 12, 6)): ShiftOverride(
          date: DateTime.utc(2026, 12, 6),
          type: ShiftDayType.work,
        ),
      };
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: false,
      );

      final planned = const ShiftNotificationPlanner(windowDays: 5).plan(
        pattern: patternFiveByTwo(),
        overrides: overrides,
        settings: settings,
        today: today,
      );

      expect(planned, hasLength(5));
      final last = planned.last;
      expect(last.id, _expectedId(DateTime.utc(2026, 12, 5), 1));
      expect(last.title, 'Turno mañana');
      expect(last.payload, 'work:2026-12-06');
      expect(last.scheduledAt, DateTime(2026, 12, 5, 20, 0));
      expect(planned.map((n) => n.payload), isNot(contains('rest:2026-12-06')));
    });

    test('día trabajo a libre cancela el aviso de turno', () {
      final overrides = <String, ShiftOverride>{
        formatCalendarDate(DateTime.utc(2026, 12, 2)): ShiftOverride(
          date: DateTime.utc(2026, 12, 2),
          type: ShiftDayType.rest,
        ),
      };
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: false,
      );

      final planned = const ShiftNotificationPlanner(windowDays: 1).plan(
        pattern: patternFiveByTwo(),
        overrides: overrides,
        settings: settings,
        today: today,
      );

      expect(planned, hasLength(1));
      final only = planned.single;
      expect(only.id, _expectedId(DateTime.utc(2026, 12, 2), 1));
      expect(only.payload, 'work:2026-12-03');
      expect(only.scheduledAt, DateTime(2026, 12, 2, 20, 0));
      expect(
        planned.map((n) => n.payload),
        isNot(contains('work:2026-12-02')),
      );
    });

    test('día trabajo a libre respeta la transición a descanso', () {
      final overrides = <String, ShiftOverride>{
        formatCalendarDate(DateTime.utc(2026, 12, 2)): ShiftOverride(
          date: DateTime.utc(2026, 12, 2),
          type: ShiftDayType.rest,
        ),
      };
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: true,
        notifyRestStart: true,
      );

      final planned = const ShiftNotificationPlanner(windowDays: 1).plan(
        pattern: patternFiveByTwo(),
        overrides: overrides,
        settings: settings,
        today: today,
      );

      expect(planned, hasLength(2));
      final restStart = planned[0];
      expect(restStart.id, _expectedId(DateTime.utc(2026, 12, 1), 2));
      expect(restStart.title, 'Empieza el descanso');
      expect(restStart.payload, 'rest:2026-12-02');
      expect(restStart.scheduledAt, DateTime(2026, 12, 1, 20, 0));

      final nextWorkEve = planned[1];
      expect(nextWorkEve.id, _expectedId(DateTime.utc(2026, 12, 2), 1));
      expect(nextWorkEve.title, 'Turno mañana');
      expect(nextWorkEve.payload, 'work:2026-12-03');
      expect(nextWorkEve.scheduledAt, DateTime(2026, 12, 2, 20, 0));
    });
  });
}
