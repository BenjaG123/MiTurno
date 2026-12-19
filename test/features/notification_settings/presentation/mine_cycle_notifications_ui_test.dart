import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/in_memory_notification_scheduler.dart';
import 'package:miturno/features/notification_settings/data/in_memory_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_coordinator.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';
import 'package:miturno/features/notification_settings/presentation/notification_settings_screen.dart';

Future<void> _pumpScreen(
  WidgetTester tester,
  NotificationCoordinator coordinator,
) async {
  await tester.pumpWidget(
    MaterialApp(home: NotificationSettingsScreen(coordinator: coordinator)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('explica los hitos, permite alternar frases y conserva la hora', (
    tester,
  ) async {
    final repository = InMemoryNotificationSettingsRepository(
      initialSettings: const NotificationSettings(enabled: true),
    );
    final scheduler = InMemoryNotificationScheduler();
    final coordinator = NotificationCoordinator(
      settingsRepository: repository,
      scheduler: scheduler,
      now: () => DateTime.utc(2026, 12, 18, 10),
    );
    addTearDown(coordinator.dispose);

    await _pumpScreen(tester, coordinator);

    final info = tester.widget<Text>(
      find.byKey(const Key('cycle-milestones-info')),
    );
    expect(info.data, contains('hitos del ciclo minero'));
    expect(info.data, contains('frases motivacionales'));

    final toggle = find.byKey(const Key('notify-motivational-quotes-switch'));
    expect(find.byKey(const Key('reminder-hour-dropdown')), findsOneWidget);

    await tester.scrollUntilVisible(toggle, 100);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(coordinator.settings.notifyMotivationalQuotes, isFalse);
    expect(repository.settings.notifyMotivationalQuotes, isFalse);
    expect(coordinator.settings.reminderHour, 20);
  });
}
