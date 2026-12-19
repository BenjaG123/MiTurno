import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/schedule_generator/data/json_validation.dart';
import 'package:miturno/features/schedule_generator/data/local_shift_override_repository.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';

import 'in_memory_key_value_store.dart';

/// Decodifica el sobre almacenado para las excepciones.
Map<String, Object?> storedEnvelope(InMemoryKeyValueStore store) {
  final raw = store.values[LocalShiftOverrideRepository.defaultStorageKey];
  expect(raw, isNotNull);
  final Object? decoded = jsonDecode(raw!);
  return requireJsonMap(decoded, 'raíz');
}

/// Devuelve el objeto `data` del sobre almacenado.
Map<String, Object?> storedData(InMemoryKeyValueStore store) {
  final envelope = storedEnvelope(store);
  expect(envelope['schemaVersion'], 1);
  return requireJsonMap(envelope['data'], 'data');
}

/// Extrae las fechas `YYYY-MM-DD` de una lista de excepciones.
List<String> dateKeysOf(List<ShiftOverride> overrides) {
  return overrides.map((override) => formatCalendarDate(override.date)).toList();
}

void main() {
  late InMemoryKeyValueStore store;
  late LocalShiftOverrideRepository repository;

  setUp(() {
    store = InMemoryKeyValueStore();
    repository = LocalShiftOverrideRepository(store);
  });

  group('lectura inicial', () {
    test('clave ausente devuelve lista vacía', () async {
      expect(await repository.listOverrides(), isEmpty);
    });

    test('cadena vacía devuelve lista vacía', () async {
      store.values[LocalShiftOverrideRepository.defaultStorageKey] = '';
      expect(await repository.listOverrides(), isEmpty);
    });
  });

  group('upsert y listado', () {
    test('guarda excepciones con y sin nota en orden ascendente', () async {
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 6),
          type: ShiftDayType.work,
          note: 'turno extra',
        ),
      );
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 2),
          type: ShiftDayType.rest,
        ),
      );

      final overrides = await repository.listOverrides();
      expect(overrides, hasLength(2));
      expect(dateKeysOf(overrides), <String>['2024-01-02', '2024-01-06']);
      expect(overrides.first.date, DateTime.utc(2024, 1, 2));
      expect(overrides.first.date.isUtc, isTrue);
      expect(overrides.first.type, ShiftDayType.rest);
      expect(overrides.first.note, isNull);
      expect(overrides.last.date, DateTime.utc(2024, 1, 6));
      expect(overrides.last.type, ShiftDayType.work);
      expect(overrides.last.note, 'turno extra');

      final data = storedData(store);
      expect(data.keys, containsAll(<String>['2024-01-02', '2024-01-06']));
      final entry = requireJsonMap(data['2024-01-06'], 'data["2024-01-06"]');
      expect(entry['date'], '2024-01-06');
      expect(entry['type'], 'work');
      expect(entry['note'], 'turno extra');
    });

    test('sobrescribir el mismo día mantiene una sola entrada', () async {
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 6),
          type: ShiftDayType.work,
          note: 'turno extra',
        ),
      );
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 3),
          type: ShiftDayType.custom,
        ),
      );
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 6),
          type: ShiftDayType.rest,
          note: 'permiso',
        ),
      );

      final overrides = await repository.listOverrides();
      expect(overrides, hasLength(2));
      expect(dateKeysOf(overrides), <String>['2024-01-03', '2024-01-06']);
      expect(overrides.last.type, ShiftDayType.rest);
      expect(overrides.last.note, 'permiso');
      expect(storedData(store), hasLength(2));
    });
  });

  group('normalización de fechas', () {
    test('una fecha con hora se guarda bajo su día de calendario', () async {
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime(2024, 1, 6, 23, 30),
          type: ShiftDayType.work,
        ),
      );

      final data = storedData(store);
      expect(data.keys, <String>['2024-01-06']);

      final overrides = await repository.listOverrides();
      expect(overrides.single.date, DateTime.utc(2024, 1, 6));
    });

    test('deleteOverride normaliza la fecha y no falla si no existe',
        () async {
      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime(2024, 1, 6, 23, 30),
          type: ShiftDayType.work,
        ),
      );

      await repository.deleteOverride(DateTime.utc(2024, 1, 6, 15));

      expect(await repository.listOverrides(), isEmpty);
      expect(storedData(store), isEmpty);

      await repository.deleteOverride(DateTime.utc(2024, 5, 1));
      expect(await repository.listOverrides(), isEmpty);
    });
  });

  group('clearRange', () {
    setUp(() async {
      for (final day in <int>[1, 3, 5, 7]) {
        await repository.upsertOverride(
          ShiftOverride(
            date: DateTime.utc(2024, 1, day),
            type: ShiftDayType.work,
          ),
        );
      }
    });

    test('elimina el rango inclusivo y conserva los extremos externos',
        () async {
      await repository.clearRange(
        DateTime(2024, 1, 3, 22, 30),
        DateTime.utc(2024, 1, 5, 23, 59),
      );

      final overrides = await repository.listOverrides();
      expect(dateKeysOf(overrides), <String>['2024-01-01', '2024-01-07']);
      expect(storedData(store).keys, containsAll(<String>[
        '2024-01-01',
        '2024-01-07',
      ]));
    });

    test('un rango de un solo día elimina ese día', () async {
      await repository.clearRange(
        DateTime.utc(2024, 1, 5),
        DateTime.utc(2024, 1, 5),
      );

      final overrides = await repository.listOverrides();
      expect(dateKeysOf(overrides), <String>[
        '2024-01-01',
        '2024-01-03',
        '2024-01-07',
      ]);
    });

    test('un rango invertido lanza ArgumentError y no modifica el almacén',
        () async {
      final before =
          store.values[LocalShiftOverrideRepository.defaultStorageKey];

      await expectLater(
        repository.clearRange(DateTime.utc(2024, 1, 5), DateTime.utc(2024, 1, 3)),
        throwsArgumentError,
      );

      expect(
        store.values[LocalShiftOverrideRepository.defaultStorageKey],
        before,
      );
      expect(await repository.listOverrides(), hasLength(4));
    });
  });

  test('clearAll deja la lista vacía y elimina la clave', () async {
    await repository.upsertOverride(
      ShiftOverride(
        date: DateTime.utc(2024, 1, 6),
        type: ShiftDayType.work,
      ),
    );

    await repository.clearAll();

    expect(await repository.listOverrides(), isEmpty);
    expect(
      store.values
          .containsKey(LocalShiftOverrideRepository.defaultStorageKey),
      isFalse,
    );
  });

  group('tolerancia a datos corruptos', () {
    final corruptPayloads = <String, String>{
      'JSON malformado': '{no-json',
      'raíz lista': '[]',
      'versión no soportada': '{"schemaVersion":2,"data":{}}',
      'data no es mapa': '{"schemaVersion":1,"data":[]}',
      'clave no canónica':
          '{"schemaVersion":1,"data":{"2024-1-6":{"date":"2024-01-06","type":"work"}}}',
      'fecha interna distinta':
          '{"schemaVersion":1,"data":{"2024-01-06":{"date":"2024-01-07","type":"work"}}}',
      'tipo desconocido':
          '{"schemaVersion":1,"data":{"2024-01-06":{"date":"2024-01-06","type":"holiday"}}}',
      'nota no textual':
          '{"schemaVersion":1,"data":{"2024-01-06":{"date":"2024-01-06","type":"work","note":5}}}',
      'corrupción parcial':
          '{"schemaVersion":1,"data":{"2024-01-01":{"date":"2024-01-01","type":"work"},"2024-01-02":{"date":"2024-01-02","type":"holiday"}}}',
    };

    for (final entry in corruptPayloads.entries) {
      test('${entry.key} devuelve lista vacía sin lanzar', () async {
        store.values[LocalShiftOverrideRepository.defaultStorageKey] =
            entry.value;

        await expectLater(repository.listOverrides(), completion(isEmpty));
      });
    }

    test('tras la corrupción un upsert deja un almacén limpio y listable',
        () async {
      store.values[LocalShiftOverrideRepository.defaultStorageKey] = '{no-json';

      await repository.upsertOverride(
        ShiftOverride(
          date: DateTime.utc(2024, 1, 6),
          type: ShiftDayType.work,
          note: 'turno extra',
        ),
      );

      final overrides = await repository.listOverrides();
      expect(overrides, hasLength(1));
      expect(overrides.single.date, DateTime.utc(2024, 1, 6));
      expect(overrides.single.note, 'turno extra');
      expect(storedData(store).keys, <String>['2024-01-06']);
    });
  });

  group('errores del almacén', () {
    test('listOverrides propaga StateError si falla read', () async {
      final failingRepository = LocalShiftOverrideRepository(
        FailingKeyValueStore(failRead: true),
      );

      await expectLater(
        failingRepository.listOverrides(),
        throwsA(isA<StateError>()),
      );
    });

    test('upsertOverride propaga StateError si falla write', () async {
      final failingRepository = LocalShiftOverrideRepository(
        FailingKeyValueStore(failWrite: true, failRead: false),
      );

      await expectLater(
        failingRepository.upsertOverride(
          ShiftOverride(
            date: DateTime.utc(2024, 1, 6),
            type: ShiftDayType.work,
          ),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('clearAll propaga StateError si falla remove', () async {
      final failingRepository = LocalShiftOverrideRepository(
        FailingKeyValueStore(failRemove: true),
      );

      await expectLater(
        failingRepository.clearAll(),
        throwsA(isA<StateError>()),
      );
    });
  });
}
