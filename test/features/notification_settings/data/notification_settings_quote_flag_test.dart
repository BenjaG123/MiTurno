import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/notification_settings/data/local_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';

import '../../schedule_generator/data/in_memory_key_value_store.dart';

void main() {
  late InMemoryKeyValueStore store;
  late LocalNotificationSettingsRepository repository;

  setUp(() {
    store = InMemoryKeyValueStore();
    repository = LocalNotificationSettingsRepository(store);
  });

  test('el campo ausente conserva el valor por defecto', () async {
    store.values[LocalNotificationSettingsRepository.defaultStorageKey] =
        jsonEncode(<String, Object?>{
      'schemaVersion': 1,
      'data': <String, Object?>{
        'enabled': true,
        'notifyWorkEve': true,
        'notifyRestStart': true,
        'reminderHour': 20,
        'reminderMinute': 0,
        'muteOnRestDays': false,
      },
    });

    final loaded = await repository.loadSettings();
    expect(loaded.notifyMotivationalQuotes, isTrue);
  });

  test('el flag desactivado se persiste y se recupera', () async {
    const settings = NotificationSettings(
      enabled: true,
      notifyMotivationalQuotes: false,
    );

    await repository.saveSettings(settings);
    expect(await repository.loadSettings(), settings);

    final raw =
        store.values[LocalNotificationSettingsRepository.defaultStorageKey]!;
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final data = decoded['data'] as Map<String, Object?>;
    expect(data['notifyMotivationalQuotes'], isFalse);
  });

  test('el valor por defecto no altera el formato guardado', () async {
    await repository.saveSettings(const NotificationSettings(enabled: true));

    final raw =
        store.values[LocalNotificationSettingsRepository.defaultStorageKey]!;
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final data = decoded['data'] as Map<String, Object?>;
    expect(data.containsKey('notifyMotivationalQuotes'), isFalse);
  });

  test('un tipo inválido vuelve a las preferencias por defecto', () async {
    store.values[LocalNotificationSettingsRepository.defaultStorageKey] =
        jsonEncode(<String, Object?>{
      'schemaVersion': 1,
      'data': <String, Object?>{
        'enabled': true,
        'notifyWorkEve': true,
        'notifyRestStart': true,
        'reminderHour': 20,
        'reminderMinute': 0,
        'muteOnRestDays': false,
        'notifyMotivationalQuotes': 'false',
      },
    });

    await expectLater(
      repository.loadSettings(),
      completion(const NotificationSettings()),
    );
  });
}
