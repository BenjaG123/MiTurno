import 'package:miturno/core/storage/key_value_store.dart';

/// Implementación en memoria de [KeyValueStore] para pruebas.
///
/// No usa plugins ni estado global: cada instancia expone su mapa [values]
/// para poder inspeccionar o sembrar el contenido almacenado.
class InMemoryKeyValueStore implements KeyValueStore {
  /// Crea un almacén vacío o con los [initialValues] indicados.
  InMemoryKeyValueStore([Map<String, String>? initialValues])
      : values = <String, String>{...?initialValues};

  /// Contenido actual del almacén.
  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

/// Variante de [InMemoryKeyValueStore] que simula fallos del almacén.
///
/// Activa cada fallo con su bandera y lanza un [StateError] en la operación
/// correspondiente; en caso contrario delega en [InMemoryKeyValueStore].
class FailingKeyValueStore extends InMemoryKeyValueStore {
  /// Crea un almacén con los [initialValues] y fallos indicados.
  FailingKeyValueStore({
    Map<String, String>? initialValues,
    this.failRead = false,
    this.failWrite = false,
    this.failRemove = false,
  }) : super(initialValues);

  /// Hace fallar [read] cuando es `true`.
  bool failRead;

  /// Hace fallar [write] cuando es `true`.
  bool failWrite;

  /// Hace fallar [remove] cuando es `true`.
  bool failRemove;

  @override
  Future<String?> read(String key) async {
    if (failRead) {
      throw StateError('fallo de lectura');
    }
    return super.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrite) {
      throw StateError('fallo de escritura');
    }
    return super.write(key, value);
  }

  @override
  Future<void> remove(String key) async {
    if (failRemove) {
      throw StateError('fallo de eliminación');
    }
    return super.remove(key);
  }
}
