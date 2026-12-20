import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Clave de localStorage leída por `web/index.html`.
const String _storageKey = 'mt_configurator_open';

/// Último valor publicado, para no escribir en cada reconstrucción.
bool? _lastValue;

/// Publica el flag en `window.mt_configurator_open` y en `localStorage`.
///
/// `localStorage` permite leerlo aunque no haya acceso a la variable de
/// `window`; si el navegador lo bloquea (modo privado), queda la variable
/// global.
void setConfiguratorOpenFlag(bool isOpen) {
  if (_lastValue == isOpen) {
    return;
  }
  _lastValue = isOpen;
  final global = globalContext;
  global['mt_configurator_open'] = isOpen.toJS;
  try {
    final storage = global['localStorage'] as JSObject;
    if (isOpen) {
      storage.callMethod<JSAny?>('setItem'.toJS, _storageKey.toJS, '1'.toJS);
    } else {
      storage.callMethod<JSAny?>('removeItem'.toJS, _storageKey.toJS);
    }
  } catch (_) {
    // localStorage no disponible: basta con la variable de window.
  }
}
