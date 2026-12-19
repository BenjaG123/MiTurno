import 'shift_override.dart';

/// Contrato de persistencia de las excepciones manuales de jornada.
///
/// Las excepciones se identifican por su fecha de calendario normalizada, de
/// modo que solo puede existir una entrada por día. Es Dart puro: la
/// implementación concreta vive en la capa de datos.
abstract interface class ShiftOverrideRepository {
  /// Devuelve todas las excepciones ordenadas por fecha ascendente.
  Future<List<ShiftOverride>> listOverrides();

  /// Inserta o reemplaza la excepción correspondiente a su fecha.
  Future<void> upsertOverride(ShiftOverride override);

  /// Elimina la excepción de [date] si existe; en caso contrario no hace nada.
  Future<void> deleteOverride(DateTime date);

  /// Elimina las excepciones entre [start] y [end], ambos inclusive.
  ///
  /// Lanza un [ArgumentError] si [start] es posterior a [end].
  Future<void> clearRange(DateTime start, DateTime end);

  /// Elimina todas las excepciones almacenadas.
  Future<void> clearAll();
}
