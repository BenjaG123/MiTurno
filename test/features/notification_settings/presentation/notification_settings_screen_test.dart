import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/in_memory_notification_scheduler.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:miturno/features/notification_settings/data/in_memory_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_coordinator.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/presentation/notification_settings_screen.dart';

DateTime _fixedNow() => DateTime(2026, 12, 18, 10, 0);

/// Repositorio con carga diferida para observar el estado de carga.
class _DelayedLoadRepository extends InMemoryNotificationSettingsRepository {
  final Completer<void> loadCompleter = Completer<void>();

  @override
  Future<NotificationSettings> loadSettings() async {
    loadCalls++;
    await loadCompleter.future;
    return settings;
  }
}

NotificationCoordinator _createCoordinator({
  required InMemoryNotificationSettingsRepository repository,
  required InMemoryNotificationScheduler scheduler,
}) {
  return NotificationCoordinator(
    settingsRepository: repository,
    scheduler: scheduler,
    now: _fixedNow,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  NotificationCoordinator coordinator,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NotificationSettingsScreen(coordinator: coordinator),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String? _textOf(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<Text>(finder).data;
}

bool _switchValue(WidgetTester tester, String key) {
  return tester.widget<SwitchListTile>(find.byKey(Key(key))).value;
}

void main() {
  testWidgets('muestra el estado de carga mientras el repositorio responde', (
    tester,
  ) async {
    final repository = _DelayedLoadRepository();
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationSettingsScreen(coordinator: coordinator),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('notification-settings-loading')),
      findsOneWidget,
    );

    repository.loadCompleter.complete();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('notification-settings-loading')),
      findsNothing,
    );
    expect(find.byKey(const Key('notification-settings-screen')), findsOneWidget);
  });

  testWidgets('activa y desactiva los recordatorios persistiendo el cambio', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository();
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(_switchValue(tester, 'notifications-enabled-switch'), isFalse);
    expect(repository.loadCalls, 1);

    await _tapKey(tester, 'notifications-enabled-switch');

    expect(_switchValue(tester, 'notifications-enabled-switch'), isTrue);
    expect(coordinator.settings.enabled, isTrue);
    expect(repository.settings.enabled, isTrue);
    expect(repository.saveCalls, 1);

    await _tapKey(tester, 'notifications-enabled-switch');

    expect(_switchValue(tester, 'notifications-enabled-switch'), isFalse);
    expect(coordinator.settings.enabled, isFalse);
    expect(repository.settings.enabled, isFalse);
    expect(repository.saveCalls, 2);
  });

  testWidgets('persiste los avisos de víspera, descanso y silencio', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository(
      initialSettings: const NotificationSettings(enabled: true),
    );
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(_switchValue(tester, 'notify-work-eve-switch'), isTrue);
    expect(_switchValue(tester, 'notify-rest-start-switch'), isTrue);
    expect(_switchValue(tester, 'mute-on-rest-days-switch'), isFalse);

    await _tapKey(tester, 'notify-work-eve-switch');
    expect(coordinator.settings.notifyWorkEve, isFalse);
    expect(repository.settings.notifyWorkEve, isFalse);

    await _tapKey(tester, 'notify-rest-start-switch');
    expect(coordinator.settings.notifyRestStart, isFalse);
    expect(repository.settings.notifyRestStart, isFalse);

    await _tapKey(tester, 'mute-on-rest-days-switch');
    expect(coordinator.settings.muteOnRestDays, isTrue);
    expect(repository.settings.muteOnRestDays, isTrue);
    expect(repository.saveCalls, 3);
  });

  testWidgets('cambia la hora y el minuto del aviso desde los desplegables', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository();
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(_textOf(tester, 'reminder-time-summary'), '20:00');

    await tester.tap(find.byKey(const Key('reminder-hour-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('21').last);
    await tester.pumpAndSettle();

    expect(coordinator.settings.reminderHour, 21);
    expect(repository.settings.reminderHour, 21);
    expect(_textOf(tester, 'reminder-time-summary'), '21:00');

    await tester.tap(find.byKey(const Key('reminder-minute-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('05').last);
    await tester.pumpAndSettle();

    expect(coordinator.settings.reminderMinute, 5);
    expect(repository.settings.reminderMinute, 5);
    expect(_textOf(tester, 'reminder-time-summary'), '21:05');
  });

  testWidgets('muestra el permiso denegado y permite volver a solicitarlo', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository();
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.denied,
      requestResult: NotificationPermissionStatus.denied,
    );
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(
      _textOf(tester, 'permission-status'),
      contains('denegado'),
    );
    expect(
      find.byKey(const Key('request-permission-button')),
      findsOneWidget,
    );

    await _tapKey(tester, 'request-permission-button');

    expect(scheduler.requestPermissionCalls, 1);
    expect(coordinator.permission, NotificationPermissionStatus.denied);
    expect(
      _textOf(tester, 'permission-status'),
      contains('denegado'),
    );
    expect(
      find.byKey(const Key('request-permission-button')),
      findsOneWidget,
    );
  });

  testWidgets('oculta el botón de permiso cuando la solicitud se concede', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository();
    final scheduler = InMemoryNotificationScheduler(
      permission: NotificationPermissionStatus.notDetermined,
      requestResult: NotificationPermissionStatus.granted,
    );
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(
      _textOf(tester, 'permission-status'),
      'Permiso de notificaciones no solicitado',
    );

    await _tapKey(tester, 'request-permission-button');

    expect(scheduler.requestPermissionCalls, 1);
    expect(coordinator.permission, NotificationPermissionStatus.granted);
    expect(
      _textOf(tester, 'permission-status'),
      'Permiso de notificaciones concedido',
    );
    expect(
      find.byKey(const Key('request-permission-button')),
      findsNothing,
    );
  });

  testWidgets('avisa con un SnackBar cuando el guardado falla', (tester) async {
    final repository = InMemoryNotificationSettingsRepository()
      ..saveError = Exception('fallo de guardado simulado');
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    await _tapKey(tester, 'notifications-enabled-switch');

    expect(
      find.text('No se pudieron guardar las preferencias'),
      findsOneWidget,
    );
    expect(coordinator.settings.enabled, isFalse);
    expect(repository.settings.enabled, isFalse);
    expect(_switchValue(tester, 'notifications-enabled-switch'), isFalse);
  });

  testWidgets('muestra el error de carga y usa las preferencias por defecto', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository(
      initialSettings: const NotificationSettings(enabled: true),
    )..loadError = Exception('fallo de carga simulado');
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = _createCoordinator(
      repository: repository,
      scheduler: scheduler,
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    expect(
      find.byKey(const Key('notification-settings-load-error')),
      findsOneWidget,
    );
    expect(_switchValue(tester, 'notifications-enabled-switch'), isFalse);
    expect(coordinator.loadError, isNotNull);
  });
}
