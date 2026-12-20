import 'configurator_flag_stub.dart'
    if (dart.library.js_interop) 'configurator_flag_web.dart' as impl;

/// Publica en la plataforma si el configurador/editor de jornada está visible.
///
/// `web/index.html` lo usa para ocultar el botón flotante de avisos mientras el
/// usuario configura o edita su jornada. En plataformas sin JavaScript no hace
/// nada.
void setConfiguratorOpenFlag(bool isOpen) =>
    impl.setConfiguratorOpenFlag(isOpen);

/// Publica en la plataforma si la pantalla de ajustes de avisos está visible.
///
/// `web/index.html` solo muestra el botón flotante de avisos mientras este flag
/// está activo. En plataformas sin JavaScript no hace nada.
void setNotificationsScreenOpenFlag(bool isOpen) =>
    impl.setNotificationsScreenOpenFlag(isOpen);
