import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/in_memory_notification_scheduler.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:miturno/features/notification_settings/data/in_memory_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_coordinator.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/domain/shift_notification_planner.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

final DateTime _today = DateTime.utc(2026, 12, 1);
DateTime _clockNow() => DateTime(2026, 12, 1, 10, 0);

int _id(DateTime day, int suffix) {
  return (day.year * 10000 + day.month * 100 + day.day) * 10 + suffix;
}

ShiftPattern _fiveByTwo() => ShiftPattern.fiveByTwo(
      id: '5x2',
      name: '5x2',
      anchorDate: _today,
    );

ShiftPattern _sevenBySeven() => ShiftPattern.sevenBySeven(
      id: '7x7',
      name: '7x7',
      anchorDate: _today,
    );

class _RequestPermissionErrorScheduler extends InMemoryNotificationScheduler {
  _RequestPermissionErrorScheduler({super.permission});

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    requestPermissionCalls++;
    throw StateError('permiso falló');
  }
}

class _PausableCheckScheduler extends InMemoryNotificationScheduler {
  Completer<void>? pauseGate;
  final Completer<void> checkStarted = Completer<void>();

  @override
  Future<NotificationPermissionStatus> checkPermission() async {
    final gate = pauseGate;
    if (gate != null) {
      pauseGate = null;
      if (!checkStarted.isCompleted) {
        checkStarted.complete();
      }
      await gate.future;
    }
    return super.checkPermission();
  }
}

void main() {
  group('load', () {
    test('carga settings del repositorio, permiso y diagnósticos', () async {
      const stored = NotificationSettings(
        enabled: true,
        reminderHour: 7,
        reminderMinute: 15,
      );
      final repository =
          InMemoryNotificationSettingsRepository(initialSettings: stored);
      final scheduler = InMemoryNotificationScheduler(
        permission: NotificationPermissionStatus.granted,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.load();

      expect(coordinator.settings, stored);
      expect(coordinator.loadError, isNull);
      expect(coordinator.isLoading, isFalse);
      expect(coordinator.lastError, isNull);
      expect(coordinator.permission, NotificationPermissionStatus.granted);
      expect(
        coordinator.diagnostics,
        const NotificationSchedulerDiagnostics(
          initialized: true,
          permission: NotificationPermissionStatus.granted,
          scheduledCount: 0,
          platform: 'in-memory',
        ),
      );
      expect(repository.loadCalls, 1);
      expect(scheduler.initializeCalls, 1);
      expect(scheduler.checkPermissionCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.cancelAllCalls, 0);
    });

    test('error del repositorio queda en loadError y usa defaults', () async {
      final repository = InMemoryNotificationSettingsRepository();
      repository.loadError = StateError('repositorio roto');
      final scheduler = InMemoryNotificationScheduler(
        permission: NotificationPermissionStatus.denied,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.load();

      expect(coordinator.settings, const NotificationSettings());
      expect(coordinator.loadError, isA<StateError>());
      expect(coordinator.loadError.toString(), contains('repositorio roto'));
      expect(coordinator.isLoading, isFalse);
      expect(coordinator.permission, NotificationPermissionStatus.denied);
      expect(coordinator.diagnostics, isNotNull);
      expect(repository.loadCalls, 1);
      expect(scheduler.initializeCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
    });
  });

  group('reschedule', () {
    test('sin load previo carga preferencias de forma perezosa y programa',
        () async {
      const stored = NotificationSettings(enabled: true);
      final repository =
          InMemoryNotificationSettingsRepository(initialSettings: stored);
      final scheduler = InMemoryNotificationScheduler();
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(repository.loadCalls, 1);
      expect(coordinator.settings, stored);
      expect(coordinator.loadError, isNull);
      expect(coordinator.lastError, isNull);
      expect(coordinator.permission, NotificationPermissionStatus.granted);
      expect(scheduler.initializeCalls, 1);
      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduleAllCalls, 1);
      expect(scheduler.scheduled, hasLength(3));
      expect(
        scheduler.scheduled.map((n) => n.payload).toList(growable: false),
        <String>[
          'work:2026-12-02',
          'work:2026-12-03',
          'work:2026-12-04',
        ],
      );

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(repository.loadCalls, 1);
      expect(scheduler.scheduleAllCalls, 2);
      expect(scheduler.cancelAllCalls, 2);
    });

    test('sin patrón cancela sin programar', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler();
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: null,
        overrides: const <String, ShiftOverride>{},
      );

      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.scheduled, isEmpty);
      expect(coordinator.lastError, isNull);
    });

    test('enabled=false cancela sin programar', () async {
      final repository = InMemoryNotificationSettingsRepository();
      final scheduler = InMemoryNotificationScheduler();
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(repository.loadCalls, 1);
      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.scheduled, isEmpty);
      expect(coordinator.lastError, isNull);
    });

    test('permiso denegado cancela sin programar', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler(
        permission: NotificationPermissionStatus.denied,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.scheduled, isEmpty);
      expect(coordinator.permission, NotificationPermissionStatus.denied);
      expect(coordinator.lastError, isNull);
    });

    test('granted + patrón programa el plan esperado', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler(
        permission: NotificationPermissionStatus.granted,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      final overrides = <String, ShiftOverride>{
        formatCalendarDate(DateTime.utc(2026, 12, 2)): ShiftOverride(
          date: DateTime.utc(2026, 12, 2),
          type: ShiftDayType.rest,
        ),
      };

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: overrides,
      );

      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduleAllCalls, 1);
      expect(coordinator.lastError, isNull);
      expect(coordinator.permission, NotificationPermissionStatus.granted);
      expect(coordinator.diagnostics?.scheduledCount, 3);

      final scheduled = scheduler.scheduled;
      expect(scheduled, hasLength(3));

      expect(scheduled[0].id, _id(DateTime.utc(2026, 12, 1), 2));
      expect(scheduled[0].title, 'Empieza el descanso');
      expect(scheduled[0].payload, 'rest:2026-12-02');
      expect(scheduled[0].scheduledAt, DateTime(2026, 12, 1, 20, 0));

      expect(scheduled[1].id, _id(DateTime.utc(2026, 12, 2), 1));
      expect(scheduled[1].title, 'Turno mañana');
      expect(scheduled[1].payload, 'work:2026-12-03');
      expect(scheduled[1].scheduledAt, DateTime(2026, 12, 2, 20, 0));

      expect(scheduled[2].id, _id(DateTime.utc(2026, 12, 3), 1));
      expect(scheduled[2].payload, 'work:2026-12-04');
      expect(scheduled[2].scheduledAt, DateTime(2026, 12, 3, 20, 0));
    });
  });

  group('requestPermission', () {
    test('actualiza permiso y reprograma con la última instantánea',
        () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler(
        permission: NotificationPermissionStatus.denied,
        requestResult: NotificationPermissionStatus.granted,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );
      expect(coordinator.permission, NotificationPermissionStatus.denied);
      expect(scheduler.scheduleAllCalls, 0);

      final status = await coordinator.requestPermission();

      expect(status, NotificationPermissionStatus.granted);
      expect(coordinator.permission, NotificationPermissionStatus.granted);
      expect(coordinator.lastError, isNull);
      expect(scheduler.requestPermissionCalls, 1);
      expect(scheduler.scheduleAllCalls, 1);
      expect(scheduler.scheduled, hasLength(3));
      expect(coordinator.diagnostics?.permission,
          NotificationPermissionStatus.granted);
    });

    test('error del scheduler devuelve denied, guarda lastError y no reprograma',
        () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = _RequestPermissionErrorScheduler(
        permission: NotificationPermissionStatus.granted,
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.load();
      expect(coordinator.permission, NotificationPermissionStatus.granted);

      final status = await coordinator.requestPermission();

      expect(status, NotificationPermissionStatus.denied);
      expect(coordinator.permission, NotificationPermissionStatus.denied);
      expect(coordinator.lastError, contains('permiso falló'));
      expect(scheduler.requestPermissionCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.scheduled, isEmpty);
    });
  });

  group('updateSettings', () {
    test('persiste, actualiza y reprograma con la última instantánea',
        () async {
      final repository = InMemoryNotificationSettingsRepository();
      final scheduler = InMemoryNotificationScheduler();
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );
      expect(scheduler.scheduleAllCalls, 0);

      const updated = NotificationSettings(
        enabled: true,
        reminderHour: 20,
        reminderMinute: 30,
      );
      await coordinator.updateSettings(updated);

      expect(repository.saveCalls, 1);
      expect(repository.settings, updated);
      expect(coordinator.settings, updated);
      expect(coordinator.loadError, isNull);
      expect(coordinator.lastError, isNull);
      expect(scheduler.scheduleAllCalls, 1);
      expect(scheduler.scheduled, hasLength(3));
      expect(
        scheduler.scheduled.every(
          (n) => n.scheduledAt.hour == 20 && n.scheduledAt.minute == 30,
        ),
        isTrue,
      );
    });

    test('error de saveSettings se propaga y conserva settings previas',
        () async {
      const previous = NotificationSettings(
        enabled: true,
        reminderHour: 7,
        reminderMinute: 0,
      );
      final repository =
          InMemoryNotificationSettingsRepository(initialSettings: previous);
      final scheduler = InMemoryNotificationScheduler();
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.load();
      expect(coordinator.settings, previous);

      repository.saveError = StateError('save falló');
      const attempted = NotificationSettings(
        enabled: false,
        reminderHour: 5,
        reminderMinute: 5,
      );

      await expectLater(
        coordinator.updateSettings(attempted),
        throwsA(isA<StateError>()),
      );

      expect(coordinator.settings, previous);
      expect(repository.settings, previous);
      expect(coordinator.lastError, contains('save falló'));
      expect(scheduler.scheduleAllCalls, 0);
    });
  });

  group('errores del scheduler', () {
    test('error de scheduleAll se guarda en lastError sin lanzar', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler(
        scheduleError: StateError('schedule falló'),
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(coordinator.lastError, contains('schedule falló'));
      expect(scheduler.scheduleAllCalls, 1);
      expect(scheduler.scheduled, isEmpty);
      expect(coordinator.isDispatching, isFalse);
    });

    test('error de initialize se guarda en lastError sin lanzar', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(enabled: true),
      );
      final scheduler = InMemoryNotificationScheduler(
        initializeError: StateError('init falló'),
      );
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 2),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      await coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );

      expect(coordinator.lastError, contains('init falló'));
      expect(scheduler.initializeCalls, 1);
      expect(scheduler.scheduleAllCalls, 0);
      expect(scheduler.cancelAllCalls, 0);
      expect(scheduler.scheduled, isEmpty);
      expect(coordinator.isDispatching, isFalse);
    });
  });

  group('carreras de reprogramaciones', () {
    test('una versión antigua no sobrescribe a la última', () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(
          enabled: true,
          notifyRestStart: false,
        ),
      );
      final scheduler = InMemoryNotificationScheduler();
      final firstScheduleStarted = Completer<void>();
      final releaseFirstSchedule = Completer<void>();
      var scheduleCalls = 0;
      scheduler.beforeSchedule = (notifications) async {
        scheduleCalls++;
        if (scheduleCalls == 1) {
          if (!firstScheduleStarted.isCompleted) {
            firstScheduleStarted.complete();
          }
          await releaseFirstSchedule.future;
        }
      };
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 5),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      final firstFuture = coordinator.reschedule(
        pattern: _sevenBySeven(),
        overrides: const <String, ShiftOverride>{},
      );
      await firstScheduleStarted.future;

      final secondFuture = coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );
      releaseFirstSchedule.complete();
      await Future.wait(<Future<void>>[firstFuture, secondFuture]);

      expect(scheduler.scheduleAllCalls, 2);
      expect(scheduler.cancelAllCalls, 2);
      expect(coordinator.isDispatching, isFalse);
      expect(coordinator.lastError, isNull);

      expect(scheduler.scheduled, hasLength(4));
      expect(
        scheduler.scheduled.map((n) => n.payload).toList(growable: false),
        <String>[
          'work:2026-12-02',
          'work:2026-12-03',
          'work:2026-12-04',
          'work:2026-12-05',
        ],
      );
      expect(scheduler.scheduleHistory, hasLength(1));
      expect(scheduler.scheduleHistory.single, scheduler.scheduled);
    });

    test('generar una versión nueva antes de terminar la antigua la aborta',
        () async {
      final repository = InMemoryNotificationSettingsRepository(
        initialSettings: const NotificationSettings(
          enabled: true,
          notifyRestStart: false,
        ),
      );
      final scheduler = _PausableCheckScheduler();
      final releaseCheck = Completer<void>();
      scheduler.pauseGate = releaseCheck;
      final coordinator = NotificationCoordinator(
        settingsRepository: repository,
        scheduler: scheduler,
        planner: const ShiftNotificationPlanner(windowDays: 5),
        now: _clockNow,
      );
      addTearDown(coordinator.dispose);

      final firstFuture = coordinator.reschedule(
        pattern: _sevenBySeven(),
        overrides: const <String, ShiftOverride>{},
      );
      await scheduler.checkStarted.future;

      final secondFuture = coordinator.reschedule(
        pattern: _fiveByTwo(),
        overrides: const <String, ShiftOverride>{},
      );
      releaseCheck.complete();
      await Future.wait(<Future<void>>[firstFuture, secondFuture]);

      expect(scheduler.scheduleAllCalls, 1);
      expect(scheduler.cancelAllCalls, 1);
      expect(coordinator.isDispatching, isFalse);
      expect(coordinator.lastError, isNull);

      expect(scheduler.scheduled, hasLength(4));
      expect(
        scheduler.scheduled.map((n) => n.payload).toList(growable: false),
        <String>[
          'work:2026-12-02',
          'work:2026-12-03',
          'work:2026-12-04',
          'work:2026-12-05',
        ],
      );
      expect(scheduler.scheduleHistory, hasLength(1));
    });
  });
}
