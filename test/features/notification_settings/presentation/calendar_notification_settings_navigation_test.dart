import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/app/app_dependencies.dart';
import 'package:miturno/app/miturno_app.dart';
import 'package:miturno/core/notifications/in_memory_notification_scheduler.dart';
import 'package:miturno/features/notification_settings/data/in_memory_notification_settings_repository.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

import '../../support/in_memory_repositories.dart';

ShiftPattern _buildSevenBySeven() => ShiftPattern.sevenBySeven(
      id: 'p1',
      name: '7x7',
      anchorDate: DateTime.utc(2026, 12, 1),
    );

void main() {
  testWidgets('el calendario abre la pantalla de notificaciones', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository(
      activePattern: _buildSevenBySeven(),
    );
    final settingsRepository = InMemoryNotificationSettingsRepository();
    final scheduler = InMemoryNotificationScheduler();

    await tester.pumpWidget(
      MiturnoApp(
        dependencies: AppDependencies(
          patternRepository: patternRepository,
          overrideRepository: InMemoryShiftOverrideRepository(),
          notificationSettingsRepository: settingsRepository,
          notificationScheduler: scheduler,
        ),
        initialMonth: DateTime.utc(2026, 12, 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calendar-screen')), findsOneWidget);
    expect(find.byKey(const Key('toggle-view-button')), findsOneWidget);
    expect(find.byKey(const Key('edit-pattern-button')), findsOneWidget);

    final settingsButton = find.byKey(
      const Key('notification-settings-button'),
    );
    expect(settingsButton, findsOneWidget);

    final loadCallsBefore = settingsRepository.loadCalls;

    await tester.tap(settingsButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('notification-settings-screen')),
      findsOneWidget,
    );
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(
      find.byKey(const Key('notifications-enabled-switch')),
      findsOneWidget,
    );
    expect(settingsRepository.loadCalls, greaterThan(loadCallsBefore));
  });
}
