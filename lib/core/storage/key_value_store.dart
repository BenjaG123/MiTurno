/// Contrato mínimo de almacenamiento clave-valor de cadenas.
///
/// Abstrae la persistencia concreta para que la capa de datos pueda probarse
/// con implementaciones en memoria y sustituir el backend sin tocar los
/// repositorios. Es Dart puro: no depende de Flutter ni de plugins.
abstract interface class KeyValueStore {
  /// Devuelve el valor asociado a [key], o `null` si no existe.
  Future<String?> read(String key);

  /// Guarda [value] bajo [key], reemplazando cualquier valor previo.
  Future<void> write(String key, String value);

  /// Elimina la entrada asociada a [key]. No falla si no existe.
  Future<void> remove(String key);
}
