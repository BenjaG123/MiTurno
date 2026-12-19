import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/in_memory_notification_scheduler.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:miturno/features/notification_settings/data/in_memory_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_coordinator.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/domain/shift_notification_planner.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';
import 'package:miturno/features/schedule_generator/presentation/schedule_controller.dart';

import '../../support/in_memory_repositories.dart';

final DateTime _today = DateTime.utc(2026, 12, 1);
DateTime _clockNow() => DateTime(2026, 12, 1, 10, 0);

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

NotificationCoordinator _buildCoordinator({
  required InMemoryNotificationScheduler scheduler,
  NotificationSettings initialSettings =
      const NotificationSettings(enabled: true),
}) {
  return NotificationCoordinator(
    settingsRepository:
        InMemoryNotificationSettingsRepository(initialSettings: initialSettings),
    scheduler: scheduler,
    planner: const ShiftNotificationPlanner(windowDays: 5),
    now: _clockNow,
  );
}

ScheduleController _buildController({
  required InMemoryShiftPatternRepository patternRepository,
  required InMemoryShiftOverrideRepository overrideRepository,
  required NotificationCoordinator coordinator,
}) {
  return ScheduleController(
    patternRepository: patternRepository,
    overrideRepository: overrideRepository,
    initialMonth: DateTime.utc(2026, 12, 1),
    notifications: coordinator,
  );
}

void main() {
  test(
      'initialize reprograma con patrón, overrides y settings activos '
      'con permiso concedido', () async {
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.granted,
    );
    final coordinator = _buildCoordinator(scheduler: scheduler);
    addTearDown(coordinator.dispose);

    final pattern = _fiveByTwo();
    final patternRepository =
        InMemoryShiftPatternRepository(activePattern: pattern);
    final overrideRepository = InMemoryShiftOverrideRepository(<ShiftOverride>[
      ShiftOverride(
        date: DateTime.utc(2026, 12, 2),
        type: ShiftDayType.rest,
      ),
    ]);
    final controller = _buildController(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);

    await controller.initialize();

    expect(controller.isLoading, isFalse);
    expect(controller.loadError, isNull);
    expect(controller.pattern?.id, '5x2');
    expect(
      controller.overrideFor(DateTime.utc(2026, 12, 2))?.type,
      ShiftDayType.rest,
    );
    expect(scheduler.scheduleAllCalls, greaterThan(0));
    expect(scheduler.scheduled, isNotEmpty);
    expect(coordinator.lastError, isNull);

    final payloads =
        scheduler.scheduled.map((n) => n.payload).toSet();
    expect(payloads, contains('rest:2026-12-02'));
    expect(payloads, contains('work:2026-12-03'));
    expect(payloads, isNot(contains('work:2026-12-02')));
  });

  test('saveActivePattern, upsertOverride y deleteOverride reprograman',
      () async {
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.granted,
    );
    final coordinator = _buildCoordinator(scheduler: scheduler);
    addTearDown(coordinator.dispose);

    final patternRepository =
        InMemoryShiftPatternRepository(activePattern: _fiveByTwo());
    final overrideRepository = InMemoryShiftOverrideRepository();
    final controller = _buildController(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    expect(scheduler.scheduleAllCalls, 1);
    expect(scheduler.scheduled, hasLength(5));

    await controller.saveActivePattern(_sevenBySeven());
    expect(patternRepository.saveCalls, 1);
    expect(controller.pattern?.id, '7x7');
    expect(scheduler.scheduleAllCalls, 2);
    expect(scheduler.scheduled, hasLength(6));
    expect(
      scheduler.scheduled.map((n) => n.payload),
      contains('work:2026-12-07'),
    );
    expect(
      scheduler.scheduled.map((n) => n.payload),
      isNot(contains('rest:2026-12-06')),
    );

    final override = ShiftOverride(
      date: DateTime.utc(2026, 12, 2),
      type: ShiftDayType.rest,
    );
    await controller.upsertOverride(override);
    expect(
      controller.overrideFor(DateTime.utc(2026, 12, 2))?.type,
      ShiftDayType.rest,
    );
    expect(
      overrideRepository.overrideOn(DateTime.utc(2026, 12, 2))?.type,
      ShiftDayType.rest,
    );
    expect(scheduler.scheduleAllCalls, 3);
    expect(scheduler.scheduled, hasLength(6));
    final afterUpsert = scheduler.scheduled.map((n) => n.payload).toSet();
    expect(afterUpsert, contains('rest:2026-12-02'));
    expect(afterUpsert, contains('work:2026-12-03'));
    expect(afterUpsert, isNot(contains('work:2026-12-02')));

    await controller.deleteOverride(DateTime.utc(2026, 12, 2));
    expect(controller.overrideFor(DateTime.utc(2026, 12, 2)), isNull);
    expect(controller.overrides, isEmpty);
    expect(overrideRepository.deletedDateKeys, contains('2026-12-02'));
    expect(scheduler.scheduleAllCalls, 4);
    expect(scheduler.scheduled, hasLength(6));
    final afterDelete = scheduler.scheduled.map((n) => n.payload).toSet();
    expect(afterDelete, contains('work:2026-12-02'));
    expect(afterDelete, contains('work:2026-12-03'));
    expect(afterDelete, isNot(contains('rest:2026-12-02')));
  });

  test('initialize conserva patrón y overrides si falla scheduleAll', () async {
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.granted,
      scheduleError: StateError('schedule roto'),
    );
    final coordinator = _buildCoordinator(scheduler: scheduler);
    addTearDown(coordinator.dispose);

    final patternRepository =
        InMemoryShiftPatternRepository(activePattern: _fiveByTwo());
    final overrideRepository = InMemoryShiftOverrideRepository(<ShiftOverride>[
      ShiftOverride(
        date: DateTime.utc(2026, 12, 2),
        type: ShiftDayType.rest,
      ),
    ]);
    final controller = _buildController(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);

    await controller.initialize();

    expect(controller.isLoading, isFalse);
    expect(controller.loadError, isNull);
    expect(controller.pattern?.id, '5x2');
    expect(
      controller.overrideFor(DateTime.utc(2026, 12, 2))?.type,
      ShiftDayType.rest,
    );
    expect(coordinator.lastError, contains('schedule roto'));
    expect(scheduler.scheduleAllCalls, 1);
    expect(scheduler.scheduled, isEmpty);
  });

  test('initialize conserva patrón y overrides si falla initialize', () async {
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.granted,
      initializeError: StateError('init roto'),
    );
    final coordinator = _buildCoordinator(scheduler: scheduler);
    addTearDown(coordinator.dispose);

    final patternRepository =
        InMemoryShiftPatternRepository(activePattern: _fiveByTwo());
    final overrideRepository = InMemoryShiftOverrideRepository(<ShiftOverride>[
      ShiftOverride(
        date: DateTime.utc(2026, 12, 2),
        type: ShiftDayType.rest,
      ),
    ]);
    final controller = _buildController(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);

    await controller.initialize();

    expect(controller.loadError, isNull);
    expect(controller.pattern?.id, '5x2');
    expect(
      controller.overrideFor(DateTime.utc(2026, 12, 2))?.type,
      ShiftDayType.rest,
    );
    expect(coordinator.lastError, contains('init roto'));
    expect(scheduler.scheduleAllCalls, 0);
    expect(scheduler.scheduled, isEmpty);
  });

  test('saveActivePattern, upsertOverride y deleteOverride toleran errores '
      'del scheduler', () async {
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.granted,
    );
    final coordinator = _buildCoordinator(scheduler: scheduler);
    addTearDown(coordinator.dispose);

    final patternRepository =
        InMemoryShiftPatternRepository(activePattern: _fiveByTwo());
    final overrideRepository = InMemoryShiftOverrideRepository();
    final controller = _buildController(
      patternRepository: patternRepository,
      overrideRepository: overrideRepository,
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    expect(controller.loadError, isNull);
    expect(scheduler.scheduled, isNotEmpty);

    scheduler.scheduleError = StateError('schedule roto');

    await controller.saveActivePattern(_sevenBySeven());
    expect(patternRepository.saveCalls, 1);
    expect(controller.pattern?.id, '7x7');
    expect(controller.loadError, isNull);
    expect(coordinator.lastError, contains('schedule roto'));
    expect(scheduler.scheduled, isEmpty);

    final override = ShiftOverride(
      date: DateTime.utc(2026, 12, 4),
      type: ShiftDayType.rest,
    );
    await controller.upsertOverride(override);
    expect(
      controller.overrideFor(DateTime.utc(2026, 12, 4))?.type,
      ShiftDayType.rest,
    );
    expect(
      overrideRepository.overrideOn(DateTime.utc(2026, 12, 4))?.type,
      ShiftDayType.rest,
    );
    expect(controller.loadError, isNull);
    expect(coordinator.lastError, contains('schedule roto'));

    await controller.deleteOverride(DateTime.utc(2026, 12, 4));
    expect(controller.overrideFor(DateTime.utc(2026, 12, 4)), isNull);
    expect(overrideRepository.overrideOn(DateTime.utc(2026, 12, 4)), isNull);
    expect(controller.loadError, isNull);
    expect(coordinator.lastError, contains('schedule roto'));
  });
}
