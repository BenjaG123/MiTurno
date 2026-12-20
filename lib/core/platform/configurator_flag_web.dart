import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Claves de `window` y `localStorage` leídas por `web/index.html`.
const String _configuratorKey = 'mt_configurator_open';
const String _notificationsKey = 'mt_notifications_screen_open';

/// Evento propio que avisa a `web/index.html` de un cambio de flag.
const String _changeEvent = 'mt-screen-flag-changed';

/// Último valor publicado de cada flag, para no escribir de más.
final Map<String, bool> _lastValues = <String, bool>{};

/// Publica si el configurador/editor de jornada está visible.
void setConfiguratorOpenFlag(bool isOpen) =>
    _setFlag(_configuratorKey, isOpen);

/// Publica si la pantalla de ajustes de avisos está visible.
void setNotificationsScreenOpenFlag(bool isOpen) =>
    _setFlag(_notificationsKey, isOpen);

/// Escribe el flag en `window` y `localStorage`, y emite el evento de cambio.
///
/// `localStorage` permite leerlo aunque no haya acceso a la variable de
/// `window`; si el navegador lo bloquea (modo privado), queda la variable
/// global.
void _setFlag(String key, bool isOpen) {
  if (_lastValues[key] == isOpen) {
    return;
  }
  _lastValues[key] = isOpen;
  final global = globalContext;
  global[key] = isOpen.toJS;
  try {
    final storage = global['localStorage'] as JSObject;
    if (isOpen) {
      storage.callMethod<JSAny?>('setItem'.toJS, key.toJS, '1'.toJS);
    } else {
      storage.callMethod<JSAny?>('removeItem'.toJS, key.toJS);
    }
  } catch (_) {
    // localStorage no disponible: basta con la variable de window.
  }
  _dispatchChange();
}

/// Emite `mt-screen-flag-changed` en `window` para refrescar la UI Web.
void _dispatchChange() {
  try {
    final constructor = globalContext['Event'] as JSFunction;
    final event = constructor.callAsConstructor<JSObject>(_changeEvent.toJS);
    globalContext.callMethod<JSAny?>('dispatchEvent'.toJS, event);
  } catch (_) {
    // Sin evento queda la revisión al cargar o el evento storage.
  }
}
