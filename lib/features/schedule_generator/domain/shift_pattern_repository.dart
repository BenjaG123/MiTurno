import 'shift_pattern.dart';

/// Contrato de persistencia del patrón de jornadas activo.
///
/// Es Dart puro: la implementación concreta vive en la capa de datos y decide
/// el formato de almacenamiento.
abstract interface class ShiftPatternRepository {
  /// Devuelve el patrón activo guardado, o `null` si no hay ninguno.
  Future<ShiftPattern?> loadActivePattern();

  /// Guarda [pattern] como patrón activo, reemplazando el anterior.
  Future<void> saveActivePattern(ShiftPattern pattern);

  /// Elimina el patrón activo almacenado.
  Future<void> clearActivePattern();
}
