import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/storage/shared_preferences_key_value_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = SharedPreferencesKeyValueStore();
  const key = 'schedule_generator.prueba';

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('read devuelve null para una clave ausente', () async {
    expect(await store.read(key), isNull);
  });

  test('write guarda el valor y read lo recupera', () async {
    await store.write(key, 'valor de prueba');

    expect(await store.read(key), 'valor de prueba');
  });

  test('write reemplaza el valor anterior', () async {
    await store.write(key, 'primero');
    await store.write(key, 'segundo');

    expect(await store.read(key), 'segundo');
  });

  test('remove elimina el valor y read vuelve a devolver null', () async {
    await store.write(key, 'valor de prueba');

    await store.remove(key);

    expect(await store.read(key), isNull);
  });

  test('remove de una clave inexistente no lanza y read sigue en null',
      () async {
    await expectLater(store.remove('schedule_generator.inexistente'),
        completes);
    expect(await store.read('schedule_generator.inexistente'), isNull);
  });
}
