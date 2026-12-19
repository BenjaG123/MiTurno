import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override.dart';
import 'package:miturno/features/schedule_generator/domain/shift_override_repository.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern_repository.dart';

/// Repositorio en memoria del patrón activo para pruebas.
class InMemoryShiftPatternRepository implements ShiftPatternRepository {
  /// Crea el repositorio con un patrón activo inicial opcional.
  InMemoryShiftPatternRepository({
    this.activePattern,
    this.loadError,
    this.saveError,
  });

  /// Patrón activo actual.
  ShiftPattern? activePattern;

  /// Error opcional que hace fallar [loadActivePattern].
  Object? loadError;

  /// Error opcional que hace fallar [saveActivePattern].
  Object? saveError;

  /// Número de llamadas a [saveActivePattern].
  int saveCalls = 0;

  /// Número de llamadas a [loadActivePattern].
  int loadCalls = 0;

  /// Número de llamadas a [clearActivePattern].
  int clearCalls = 0;

  @override
  Future<ShiftPattern?> loadActivePattern() async {
    loadCalls++;
    final error = loadError;
    if (error != null) {
      throw error;
    }
    return activePattern;
  }

  @override
  Future<void> saveActivePattern(ShiftPattern pattern) async {
    saveCalls++;
    final error = saveError;
    if (error != null) {
      throw error;
    }
    activePattern = pattern;
  }

  @override
  Future<void> clearActivePattern() async {
    clearCalls++;
    activePattern = null;
  }
}

/// Repositorio en memoria de excepciones manuales para pruebas.
class InMemoryShiftOverrideRepository implements ShiftOverrideRepository {
  /// Crea el repositorio con las excepciones iniciales opcionales.
  InMemoryShiftOverrideRepository([
    Iterable<ShiftOverride>? initialOverrides,
  ]) {
    if (initialOverrides != null) {
      for (final override in initialOverrides) {
        _overrides[formatCalendarDate(override.date)] = override;
      }
    }
  }

  final Map<String, ShiftOverride> _overrides = <String, ShiftOverride>{};

  /// Claves de fechas eliminadas mediante [deleteOverride].
  final List<String> deletedDateKeys = <String>[];

  /// Error opcional que hace fallar [listOverrides].
  Object? listError;

  /// Error opcional que hace fallar [upsertOverride].
  Object? upsertError;

  /// Error opcional que hace fallar [deleteOverride].
  Object? deleteError;

  /// Número de excepciones almacenadas.
  int get overrideCount => _overrides.length;

  /// Excepción almacenada para [date], o `null` si no existe.
  ShiftOverride? overrideOn(DateTime date) =>
      _overrides[formatCalendarDate(date)];

  /// Inserta o reemplaza directamente una excepción en memoria.
  void seedOverride(ShiftOverride override) {
    _overrides[formatCalendarDate(override.date)] = override;
  }

  @override
  Future<List<ShiftOverride>> listOverrides() async {
    final error = listError;
    if (error != null) {
      throw error;
    }
    final keys = _overrides.keys.toList()..sort();
    return <ShiftOverride>[for (final key in keys) _overrides[key]!];
  }

  @override
  Future<void> upsertOverride(ShiftOverride override) async {
    final error = upsertError;
    if (error != null) {
      throw error;
    }
    _overrides[formatCalendarDate(override.date)] = override;
  }

  @override
  Future<void> deleteOverride(DateTime date) async {
    final error = deleteError;
    if (error != null) {
      throw error;
    }
    final key = formatCalendarDate(date);
    _overrides.remove(key);
    deletedDateKeys.add(key);
  }

  @override
  Future<void> clearRange(DateTime start, DateTime end) async {
    final startDate = normalizeToUtcDate(start);
    final endDate = normalizeToUtcDate(end);
    if (startDate.isAfter(endDate)) {
      throw ArgumentError.value(
        start,
        'start',
        'La fecha de inicio no puede ser posterior a la fecha de fin',
      );
    }
    final startKey = formatCalendarDate(startDate);
    final endKey = formatCalendarDate(endDate);
    _overrides.removeWhere(
      (key, _) => key.compareTo(startKey) >= 0 && key.compareTo(endKey) <= 0,
    );
  }

  @override
  Future<void> clearAll() async {
    _overrides.clear();
  }
}
