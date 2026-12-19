import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/schedule_generator/data/json_validation.dart';
import 'package:miturno/features/schedule_generator/data/shift_override_dto.dart';
import 'package:miturno/features/schedule_generator/data/shift_pattern_dto.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

/// Decodifica un texto JSON como mapa raíz validado.
Map<String, Object?> decodeRoot(String text) {
  final Object? decoded = jsonDecode(text);
  return requireJsonMap(decoded, 'raíz');
}

/// Simula un ciclo completo de persistencia para un patrón.
ShiftPattern roundTripPattern(ShiftPattern pattern) {
  final dto = ShiftPatternDto.fromDomain(pattern);
  final text = jsonEncode(dto.toJson());
  return ShiftPatternDto.fromJson(decodeRoot(text)).toDomain();
}

/// Simula un ciclo completo de persistencia para una excepción.
ShiftOverride roundTripOverride(ShiftOverride override) {
  final dto = ShiftOverrideDto.fromDomain(override);
  final text = jsonEncode(dto.toJson());
  return ShiftOverrideDto.fromJson(decodeRoot(text)).toDomain();
}

/// Mapa JSON válido de patrón, reutilizable en las pruebas de rechazo.
Map<String, Object?> validPatternJson() => <String, Object?>{
      'id': '7x7',
      'name': '7x7',
      'workDays': 7,
      'restDays': 7,
      'anchorDate': '2024-01-01',
      'sequence': null,
    };

/// Mapa JSON válido de excepción, reutilizable en las pruebas de rechazo.
Map<String, Object?> validOverrideJson() => <String, Object?>{
      'date': '2024-01-06',
      'type': 'work',
    };

void main() {
  group('ShiftPatternDto presets', () {
    test('7x7 conserva los campos y normaliza el ancla', () {
      final pattern = ShiftPattern.sevenBySeven(
        id: '7x7',
        name: '7x7',
        anchorDate: DateTime(2024, 1, 1, 23, 30),
      );

      final dto = ShiftPatternDto.fromDomain(pattern);
      expect(dto.anchorDate, DateTime.utc(2024, 1, 1));
      expect(dto.anchorDate.isUtc, isTrue);
      expect(dto.sequence, isNull);

      final json = dto.toJson();
      expect(json['anchorDate'], '2024-01-01');
      expect(json['sequence'], isNull);

      final restored = roundTripPattern(pattern);
      expect(restored.id, '7x7');
      expect(restored.name, '7x7');
      expect(restored.workDays, 7);
      expect(restored.restDays, 7);
      expect(restored.anchorDate, DateTime.utc(2024, 1, 1));
      expect(restored.anchorDate.isUtc, isTrue);
      expect(restored.sequence, isNull);
      expect(restored.cycleLength, 14);
    });

    test('5x2 conserva los campos y normaliza el ancla', () {
      final pattern = ShiftPattern.fiveByTwo(
        id: '5x2',
        name: '5x2',
        anchorDate: DateTime.utc(2024, 1, 1, 12, 45),
      );

      final dto = ShiftPatternDto.fromDomain(pattern);
      expect(dto.anchorDate, DateTime.utc(2024, 1, 1));
      expect(dto.toJson()['anchorDate'], '2024-01-01');

      final restored = roundTripPattern(pattern);
      expect(restored.id, '5x2');
      expect(restored.name, '5x2');
      expect(restored.workDays, 5);
      expect(restored.restDays, 2);
      expect(restored.anchorDate, DateTime.utc(2024, 1, 1));
      expect(restored.sequence, isNull);
      expect(restored.cycleLength, 7);
    });

    test('3x4 conserva los campos y normaliza el ancla', () {
      final pattern = ShiftPattern.threeByFour(
        id: '3x4',
        name: '3x4',
        anchorDate: DateTime(2024, 2, 29, 8, 15),
      );

      final dto = ShiftPatternDto.fromDomain(pattern);
      expect(dto.anchorDate, DateTime.utc(2024, 2, 29));
      expect(dto.toJson()['anchorDate'], '2024-02-29');

      final restored = roundTripPattern(pattern);
      expect(restored.id, '3x4');
      expect(restored.name, '3x4');
      expect(restored.workDays, 3);
      expect(restored.restDays, 4);
      expect(restored.anchorDate, DateTime.utc(2024, 2, 29));
      expect(restored.sequence, isNull);
      expect(restored.cycleLength, 7);
    });
  });

  group('ShiftPatternDto con secuencia personalizada', () {
    test('conserva todos los tipos de día y la secuencia es inmutable', () {
      final pattern = ShiftPattern.custom(
        id: 'personalizado',
        name: 'Personalizado',
        workDays: 2,
        restDays: 2,
        anchorDate: DateTime(2024, 1, 1, 18, 45),
        sequence: <ShiftDayType>[
          ShiftDayType.work,
          ShiftDayType.work,
          ShiftDayType.custom,
          ShiftDayType.rest,
        ],
      );

      final dto = ShiftPatternDto.fromDomain(pattern);
      expect(dto.toJson()['sequence'], <String>[
        'work',
        'work',
        'custom',
        'rest',
      ]);
      expect(dto.anchorDate, DateTime.utc(2024, 1, 1));

      final restored = roundTripPattern(pattern);
      expect(restored.sequence, <ShiftDayType>[
        ShiftDayType.work,
        ShiftDayType.work,
        ShiftDayType.custom,
        ShiftDayType.rest,
      ]);
      expect(restored.dayTypeAt(2), ShiftDayType.custom);
      expect(restored.cycleLength, 4);
      expect(restored.anchorDate, DateTime.utc(2024, 1, 1));
      expect(restored.anchorDate.isUtc, isTrue);
      expect(
        () => restored.sequence!.add(ShiftDayType.work),
        throwsUnsupportedError,
      );
    });
  });

  group('ShiftOverrideDto', () {
    test('round-trip con nota', () {
      final override = ShiftOverride(
        date: DateTime.utc(2024, 1, 6),
        type: ShiftDayType.work,
        note: 'turno extra',
      );

      final dto = ShiftOverrideDto.fromDomain(override);
      expect(dto.dateKey, '2024-01-06');
      expect(dto.toJson(), <String, Object?>{
        'date': '2024-01-06',
        'type': 'work',
        'note': 'turno extra',
      });

      final restored = roundTripOverride(override);
      expect(restored.date, DateTime.utc(2024, 1, 6));
      expect(restored.type, ShiftDayType.work);
      expect(restored.note, 'turno extra');
    });

    test('round-trip sin nota omite la clave note', () {
      final override = ShiftOverride(
        date: DateTime.utc(2024, 1, 7),
        type: ShiftDayType.rest,
      );

      final dto = ShiftOverrideDto.fromDomain(override);
      final json = dto.toJson();
      expect(json.containsKey('note'), isFalse);
      expect(json['type'], 'rest');

      final restored = roundTripOverride(override);
      expect(restored.date, DateTime.utc(2024, 1, 7));
      expect(restored.type, ShiftDayType.rest);
      expect(restored.note, isNull);
    });

    test('normaliza la fecha con hora local a medianoche UTC', () {
      final dto = ShiftOverrideDto.fromDomain(
        ShiftOverride(
          date: DateTime(2024, 1, 6, 23, 30),
          type: ShiftDayType.work,
        ),
      );

      expect(dto.dateKey, '2024-01-06');
      expect(dto.date, DateTime.utc(2024, 1, 6));
      expect(dto.date.isUtc, isTrue);
    });
  });

  group('rechazos de ShiftPatternDto', () {
    test('campo id ausente', () {
      final json = validPatternJson()..remove('id');
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('campo name ausente', () {
      final json = validPatternJson()..remove('name');
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('id con tipo incorrecto', () {
      final json = validPatternJson()..['id'] = 5;
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('workDays no entero', () {
      final json = validPatternJson()..['workDays'] = '7';
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('workDays igual a cero', () {
      final json = validPatternJson()..['workDays'] = 0;
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('restDays negativo', () {
      final json = validPatternJson()..['restDays'] = -1;
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('anchorDate imposible 2024-02-30', () {
      final json = validPatternJson()..['anchorDate'] = '2024-02-30';
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('anchorDate con hora ISO', () {
      final json = validPatternJson()
        ..['anchorDate'] = '2024-01-06T00:00:00Z';
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('sequence vacía', () {
      final json = validPatternJson()..['sequence'] = <Object?>[];
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('sequence con tipo de día desconocido', () {
      final json = validPatternJson()..['sequence'] = <Object?>['holiday'];
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('sequence con elemento no textual', () {
      final json = validPatternJson()..['sequence'] = <Object?>[1];
      expect(() => ShiftPatternDto.fromJson(json), throwsFormatException);
    });

    test('mapa vacío sin campos obligatorios', () {
      expect(
        () => ShiftPatternDto.fromJson(<String, Object?>{}),
        throwsFormatException,
      );
    });
  });

  group('rechazos de ShiftOverrideDto', () {
    test('type desconocido', () {
      final json = validOverrideJson()..['type'] = 'holiday';
      expect(() => ShiftOverrideDto.fromJson(json), throwsFormatException);
    });

    test('note no textual', () {
      final json = validOverrideJson()..['note'] = 5;
      expect(() => ShiftOverrideDto.fromJson(json), throwsFormatException);
    });

    test('date ausente', () {
      final json = validOverrideJson()..remove('date');
      expect(() => ShiftOverrideDto.fromJson(json), throwsFormatException);
    });

    test('date no canónica', () {
      final json = validOverrideJson()..['date'] = '2024-1-6';
      expect(() => ShiftOverrideDto.fromJson(json), throwsFormatException);
    });
  });

  group('json_validation', () {
    test('requireCalendarDate rechaza fechas imposibles', () {
      expect(
        () => requireCalendarDate('2024-02-30', 'fecha'),
        throwsFormatException,
      );
      expect(
        () => requireCalendarDate('2024-13-01', 'fecha'),
        throwsFormatException,
      );
      expect(
        requireCalendarDate('2024-02-29', 'fecha'),
        DateTime.utc(2024, 2, 29),
      );
    });

    test('requireSchemaVersion exige la versión esperada', () {
      expect(
        requireSchemaVersion(<String, Object?>{'schemaVersion': 1},
            expected: 1),
        1,
      );
      expect(
        () => requireSchemaVersion(<String, Object?>{'schemaVersion': 2},
            expected: 1),
        throwsFormatException,
      );
      expect(
        () => requireSchemaVersion(<String, Object?>{'schemaVersion': '1'},
            expected: 1),
        throwsFormatException,
      );
    });

    test('requireJsonInt rechaza double y String', () {
      expect(
        () => requireJsonInt(<String, Object?>{'n': 7.0}, 'n'),
        throwsFormatException,
      );
      expect(
        () => requireJsonInt(<String, Object?>{'n': '7'}, 'n'),
        throwsFormatException,
      );
      expect(requireJsonInt(<String, Object?>{'n': 7}, 'n'), 7);
    });

    test('optionalJsonString distingue ausente, nulo y texto', () {
      expect(optionalJsonString(<String, Object?>{}, 'n'), isNull);
      expect(optionalJsonString(<String, Object?>{'n': null}, 'n'), isNull);
      expect(optionalJsonString(<String, Object?>{'n': 'x'}, 'n'), 'x');
      expect(
        () => optionalJsonString(<String, Object?>{'n': 5}, 'n'),
        throwsFormatException,
      );
    });

    test('requireJsonMap rechaza listas y claves no textuales', () {
      expect(() => requireJsonMap(<Object?>[], 'raíz'), throwsFormatException);
      expect(
        () => requireJsonMap(<Object?, Object?>{1: 'x'}, 'raíz'),
        throwsFormatException,
      );
      expect(
        requireJsonMap(<String, Object?>{'a': 1}, 'raíz'),
        <String, Object?>{'a': 1},
      );
    });

    test('ShiftOverrideDto.fromDomain normaliza la fecha a medianoche UTC', () {
      final dto = ShiftOverrideDto.fromDomain(
        ShiftOverride(
          date: DateTime(2024, 1, 6, 23, 30),
          type: ShiftDayType.work,
        ),
      );

      expect(dto.date, DateTime.utc(2024, 1, 6));
      expect(dto.date.isUtc, isTrue);
    });
  });
}
