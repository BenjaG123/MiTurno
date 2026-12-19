import 'calendar_date.dart';
import 'shift_day_type.dart';

/// Patrón cíclico de jornadas laborales.
///
/// Un patrón se define por un número de días de trabajo y de descanso, o por
/// una secuencia explícita de tipos de día. El ciclo se repite de forma
/// indefinida hacia delante y hacia atrás a partir de [anchorDate], que
/// siempre se normaliza a medianoche UTC.
class ShiftPattern {
  /// Crea un patrón a partir de sus días de trabajo y descanso.
  ///
  /// [workDays] y [restDays] deben ser mayores que cero; en caso contrario se
  /// lanza un [ArgumentError]. Si se proporciona [sequence], debe contener al
  /// menos un elemento y se guarda como lista inmutable.
  ShiftPattern({
    required this.id,
    required this.name,
    required this.workDays,
    required this.restDays,
    required DateTime anchorDate,
    List<ShiftDayType>? sequence,
  })  : anchorDate = normalizeToUtcDate(anchorDate),
        sequence = _immutableSequence(sequence) {
    if (workDays <= 0) {
      throw ArgumentError.value(
        workDays,
        'workDays',
        'Los días de trabajo deben ser mayores que cero',
      );
    }
    if (restDays <= 0) {
      throw ArgumentError.value(
        restDays,
        'restDays',
        'Los días de descanso deben ser mayores que cero',
      );
    }
  }

  /// Patrón de 7 días de trabajo seguidos de 7 de descanso.
  factory ShiftPattern.sevenBySeven({
    required String id,
    required String name,
    required DateTime anchorDate,
  }) {
    return ShiftPattern(
      id: id,
      name: name,
      workDays: 7,
      restDays: 7,
      anchorDate: anchorDate,
    );
  }

  /// Patrón de 5 días de trabajo seguidos de 2 de descanso.
  factory ShiftPattern.fiveByTwo({
    required String id,
    required String name,
    required DateTime anchorDate,
  }) {
    return ShiftPattern(
      id: id,
      name: name,
      workDays: 5,
      restDays: 2,
      anchorDate: anchorDate,
    );
  }

  /// Patrón de 3 días de trabajo seguidos de 4 de descanso.
  factory ShiftPattern.threeByFour({
    required String id,
    required String name,
    required DateTime anchorDate,
  }) {
    return ShiftPattern(
      id: id,
      name: name,
      workDays: 3,
      restDays: 4,
      anchorDate: anchorDate,
    );
  }

  /// Patrón definido por una [sequence] explícita de tipos de día.
  ///
  /// La secuencia debe tener al menos un elemento; en caso contrario se lanza
  /// un [ArgumentError]. Los valores de [workDays] y [restDays] se conservan
  /// como metadatos del patrón y deben ser mayores que cero.
  factory ShiftPattern.custom({
    required String id,
    required String name,
    required int workDays,
    required int restDays,
    required DateTime anchorDate,
    required List<ShiftDayType> sequence,
  }) {
    return ShiftPattern(
      id: id,
      name: name,
      workDays: workDays,
      restDays: restDays,
      anchorDate: anchorDate,
      sequence: sequence,
    );
  }

  /// Identificador estable del patrón.
  final String id;

  /// Nombre legible del patrón.
  final String name;

  /// Días de trabajo dentro de un ciclo (metadato del patrón).
  final int workDays;

  /// Días de descanso dentro de un ciclo (metadato del patrón).
  final int restDays;

  /// Fecha de referencia del ciclo, normalizada a medianoche UTC.
  final DateTime anchorDate;

  /// Secuencia explícita de tipos de día, o `null` si el ciclo se deduce de
  /// [workDays] y [restDays]. Cuando existe es inmutable.
  final List<ShiftDayType>? sequence;

  /// Longitud del ciclo en días.
  int get cycleLength => sequence?.length ?? workDays + restDays;

  /// Tipo de día correspondiente a [cycleIndex] dentro del ciclo.
  ///
  /// Con secuencia explícita devuelve el elemento en esa posición. Sin
  /// secuencia, los primeros [workDays] índices son de trabajo y el resto de
  /// descanso. [cycleIndex] debe estar dentro del ciclo.
  ShiftDayType dayTypeAt(int cycleIndex) {
    final currentSequence = sequence;
    if (currentSequence != null) {
      return currentSequence[cycleIndex];
    }
    return cycleIndex < workDays ? ShiftDayType.work : ShiftDayType.rest;
  }

  static List<ShiftDayType>? _immutableSequence(
    List<ShiftDayType>? sequence,
  ) {
    if (sequence == null) {
      return null;
    }
    if (sequence.isEmpty) {
      throw ArgumentError.value(
        sequence,
        'sequence',
        'La secuencia debe contener al menos un día',
      );
    }
    return List<ShiftDayType>.unmodifiable(sequence);
  }
}
