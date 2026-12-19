import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/notification_settings/data/local_notification_settings_repository.dart';
import 'package:miturno/features/notification_settings/domain/notification_settings.dart';

import '../../schedule_generator/data/in_memory_key_value_store.dart';

const Map<String, Object?> _validData = <String, Object?>{
  'enabled': true,
  'notifyWorkEve': true,
  'notifyRestStart': true,
  'reminderHour': 20,
  'reminderMinute': 0,
  'muteOnRestDays': false,
};

Map<String, Object?> _copyValidData([
  Map<String, Object?> Function(Map<String, Object?> data)? mutate,
]) {
  final copy = Map<String, Object?>.of(_validData);
  return mutate == null ? copy : mutate(copy);
}

void main() {
  late InMemoryKeyValueStore store;
  late LocalNotificationSettingsRepository repository;

  setUp(() {
    store = InMemoryKeyValueStore();
    repository = LocalNotificationSettingsRepository(store);
  });

  group('lectura inicial', () {
    test('clave ausente devuelve defaults', () async {
      expect(await repository.loadSettings(), const NotificationSettings());
    });

    test('clave vacía devuelve defaults', () async {
      store.values[LocalNotificationSettingsRepository.defaultStorageKey] = '';
      expect(await repository.loadSettings(), const NotificationSettings());
    });

    test('clave con solo espacios devuelve defaults', () async {
      store.values[LocalNotificationSettingsRepository.defaultStorageKey] =
          '   ';
      expect(await repository.loadSettings(), const NotificationSettings());
    });
  });

  group('guardar y cargar', () {
    test('round-trip de settings no-default con sobre versionado', () async {
      const settings = NotificationSettings(
        enabled: true,
        notifyWorkEve: false,
        notifyRestStart: false,
        reminderHour: 7,
        reminderMinute: 45,
        muteOnRestDays: true,
      );

      await repository.saveSettings(settings);
      final loaded = await repository.loadSettings();

      expect(loaded, settings);
      final raw = store.values[LocalNotificationSettingsRepository
          .defaultStorageKey];
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, Object?>;
      expect(
        decoded['schemaVersion'],
        LocalNotificationSettingsRepository.currentSchemaVersion,
      );
      expect(decoded['data'], <String, Object?>{
        'enabled': true,
        'notifyWorkEve': false,
        'notifyRestStart': false,
        'reminderHour': 7,
        'reminderMinute': 45,
        'muteOnRestDays': true,
      });
    });

    test('respeta una storageKey personalizada', () async {
      final customRepository = LocalNotificationSettingsRepository(
        store,
        storageKey: 'custom.notifications',
      );
      const settings = NotificationSettings(enabled: true, reminderHour: 8);

      await customRepository.saveSettings(settings);

      expect(store.values.containsKey('custom.notifications'), isTrue);
      expect(
        store.values
            .containsKey(LocalNotificationSettingsRepository.defaultStorageKey),
        isFalse,
      );
      expect(await customRepository.loadSettings(), settings);
    });
  });

  group('tolerancia a datos inválidos', () {
    Map<String, String> buildCorruptPayloads() {
      final payloads = <String, String>{
        'JSON malformado': '{no-json',
        'raíz lista': '[]',
        'raíz cadena': '"texto"',
        'raíz número': '42',
        'sin schemaVersion':
            jsonEncode(<String, Object?>{'data': _validData}),
        'versión no soportada': jsonEncode(<String, Object?>{
          'schemaVersion': 2,
          'data': _validData,
        }),
        'versión de tipo string': jsonEncode(<String, Object?>{
          'schemaVersion': '1',
          'data': _validData,
        }),
        'sin data': jsonEncode(<String, Object?>{'schemaVersion': 1}),
        'data lista': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': <Object?>[],
        }),
        'data string': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': 'no-es-objeto',
        }),
        'enabled string': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['enabled'] = 'true'),
        }),
        'notifyWorkEve int': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['notifyWorkEve'] = 1),
        }),
        'notifyRestStart int': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['notifyRestStart'] = 0),
        }),
        'muteOnRestDays string': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['muteOnRestDays'] = 'false'),
        }),
        'reminderHour bool': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderHour'] = true),
        }),
        'reminderHour decimal': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderHour'] = 20.5),
        }),
        'reminderMinute string': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderMinute'] = '30'),
        }),
        'reminderMinute bool': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderMinute'] = false),
        }),
        'reminderHour 24': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderHour'] = 24),
        }),
        'reminderHour -1': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderHour'] = -1),
        }),
        'reminderMinute 60': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderMinute'] = 60),
        }),
        'reminderMinute -1': jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..['reminderMinute'] = -1),
        }),
      };
      for (final field in _validData.keys) {
        payloads['campo faltante $field'] = jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'data': _copyValidData((data) => data..remove(field)),
        });
      }
      return payloads;
    }

    final corruptPayloads = buildCorruptPayloads();
    for (final entry in corruptPayloads.entries) {
      test('${entry.key} devuelve defaults sin lanzar', () async {
        store.values[LocalNotificationSettingsRepository.defaultStorageKey] =
            entry.value;

        await expectLater(
          repository.loadSettings(),
          completion(const NotificationSettings()),
        );
      });
    }
  });

  group('errores del almacén', () {
    test('loadSettings propaga StateError si falla read', () async {
      final failingRepository = LocalNotificationSettingsRepository(
        FailingKeyValueStore(failRead: true),
      );

      await expectLater(
        failingRepository.loadSettings(),
        throwsA(isA<StateError>()),
      );
    });

    test('saveSettings propaga StateError si falla write', () async {
      final failingRepository = LocalNotificationSettingsRepository(
        FailingKeyValueStore(failWrite: true),
      );

      await expectLater(
        failingRepository.saveSettings(
          const NotificationSettings(enabled: true),
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
