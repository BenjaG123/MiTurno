import 'package:shared_preferences/shared_preferences.dart';

import 'key_value_store.dart';

/// Implementación de [KeyValueStore] sobre `shared_preferences`.
///
/// Cada operación obtiene la instancia vigente de [SharedPreferences], de modo
/// que la clase no conserva estado propio y puede compartirse como constante.
/// Las escrituras y eliminaciones comprueban el resultado booleano que informa
/// la plataforma y lanzan un [StateError] si notifica un fallo.
class SharedPreferencesKeyValueStore implements KeyValueStore {
  /// Crea un almacén sin estado propio.
  const SharedPreferencesKeyValueStore();

  @override
  Future<String?> read(String key) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(key, value);
    if (!saved) {
      throw StateError(
        'No se pudo guardar la clave "$key" en SharedPreferences',
      );
    }
  }

  @override
  Future<void> remove(String key) async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(key);
    if (!removed) {
      throw StateError(
        'No se pudo eliminar la clave "$key" de SharedPreferences',
      );
    }
  }
}
