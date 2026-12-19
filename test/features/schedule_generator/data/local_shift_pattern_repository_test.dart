import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/schedule_generator/data/json_validation.dart';
import 'package:miturno/features/schedule_generator/data/local_shift_pattern_repository.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

import 'in_memory_key_value_store.dart';

/// Decodifica el sobre almacenado para el patrón activo.
Map<String, Object?> storedEnvelope(InMemoryKeyValueStore store) {
  final raw = store.values[LocalShiftPatternRepository.defaultStorageKey];
  expect(raw, isNotNull);
  final Object? decoded = jsonDecode(raw!);
  return requireJsonMap(decoded, 'raíz');
}

void main() {
  late InMemoryKeyValueStore store;
  late LocalShiftPatternRepository repository;

  setUp(() {
    store = InMemoryKeyValueStore();
    repository = LocalShiftPatternRepository(store);
  });

  group('lectura inicial', () {
    test('clave ausente devuelve null', () async {
      expect(await repository.loadActivePattern(), isNull);
    });

    test('cadena vacía devuelve null', () async {
      store.values[LocalShiftPatternRepository.defaultStorageKey] = '';
      expect(await repository.loadActivePattern(), isNull);
    });

    test('cadena solo con espacios devuelve null', () async {
      store.values[LocalShiftPatternRepository.defaultStorageKey] = '   ';
      expect(await repository.loadActivePattern(), isNull);
    });
  });

  group('guardar y cargar', () {
    test('7x7 se persiste con el sobre versionado', () async {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: DateTime(2024, 1, 1, 23, 30),
      );

      await repository.saveActivePattern(pattern);
      final loaded = await repository.loadActivePattern();

      expect(loaded, isNotNull);
      expect(loaded!.id, '7x7');
      expect(loaded.name, '7x7');
      expect(loaded.workDays, 7);
      expect(loaded.restDays, 7);
      expect(loaded.anchorDate, DateTime.utc(2024, 1, 1));
      expect(loaded.anchorDate.isUtc, isTrue);
      expect(loaded.sequence, isNull);
      expect(loaded.cycleLength, 14);

      final envelope = storedEnvelope(store);
      expect(envelope['schemaVersion'], 1);
      final data = requireJsonMap(envelope['data'], 'data');
      expect(data['anchorDate'], '2024-01-01');
    });

    test('guardar 5x2 y luego sobrescribir con custom deja un solo valor',
        () async {
      await repository.saveActivePattern(
        ShiftPattern.fiveByTwo(
          id: '5x2',
          name: '5x2',
          anchorDate: DateTime.utc(2024, 1, 1),
        ),
      );
      await repository.saveActivePattern(
        ShiftPattern.custom(
          id: 'personalizado',
          name: 'Personalizado',
          workDays: 2,
          restDays: 2,
          anchorDate: DateTime.utc(2024, 1, 1),
          sequence: <ShiftDayType>[
            ShiftDayType.work,
            ShiftDayType.work,
            ShiftDayType.custom,
            ShiftDayType.rest,
          ],
        ),
      );

      final loaded = await repository.loadActivePattern();
      expect(loaded, isNotNull);
      expect(loaded!.id, 'personalizado');
      expect(loaded.cycleLength, 4);
      expect(loaded.sequence, <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.custom,
        ShiftDayType.rest,
      ]);
      expect(loaded.dayTypeAt(2), ShiftDayType.custom);
      expect(() => loaded.sequence!.add(ShiftDayType.rest),
          throwsUnsupportedError);
      expect(store.values, hasLength(1));
    });
  });

  test('clearActivePattern elimina la clave y la carga devuelve null',
      () async {
    await repository.saveActivePattern(
      ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: DateTime.utc(2024, 1, 1),
      ),
    );

    await repository.clearActivePattern();

    expect(await repository.loadActivePattern(), isNull);
    expect(
      store.values.containsKey(LocalShiftPatternRepository.defaultStorageKey),
      isFalse,
    );
  });

  group('tolerancia a datos corruptos', () {
    final corruptPayloads = <String, String>{
      'JSON malformado': '{no-json',
      'raíz lista': '[]',
      'sin schemaVersion':
          '{"data":{"id":"x","name":"x","workDays":1,"restDays":1,"anchorDate":"2024-01-01"}}',
      'versión no soportada': '{"schemaVersion":2,"data":{}}',
      'sin data': '{"schemaVersion":1}',
      'workDays cero':
          '{"schemaVersion":1,"data":{"id":"x","name":"x","workDays":0,"restDays":1,"anchorDate":"2024-01-01"}}',
      'anchorDate inválida':
          '{"schemaVersion":1,"data":{"id":"x","name":"x","workDays":1,"restDays":1,"anchorDate":"2024-02-30"}}',
    };

    for (final entry in corruptPayloads.entries) {
      test('${entry.key} devuelve null sin lanzar', () async {
        store.values[LocalShiftPatternRepository.defaultStorageKey] =
            entry.value;

        await expectLater(repository.loadActivePattern(), completion(isNull));
      });
    }
  });

  group('errores del almacén', () {
    test('loadActivePattern propaga StateError si falla read', () async {
      final failingRepository = LocalShiftPatternRepository(
        FailingKeyValueStore(failRead: true),
      );

      await expectLater(
        failingRepository.loadActivePattern(),
        throwsA(isA<StateError>()),
      );
    });

    test('saveActivePattern propaga StateError si falla write', () async {
      final failingRepository = LocalShiftPatternRepository(
        FailingKeyValueStore(failWrite: true),
      );

      await expectLater(
        failingRepository.saveActivePattern(
          ShiftPattern.sevenBySeven(
            id: '7x7',
            name: '7x7',
            anchorDate: DateTime.utc(2024, 1, 1),
          ),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('clearActivePattern propaga StateError si falla remove', () async {
      final failingRepository = LocalShiftPatternRepository(
        FailingKeyValueStore(failRemove: true),
      );

      await expectLater(
        failingRepository.clearActivePattern(),
        throwsA(isA<StateError>()),
      );
    });
  });
}
