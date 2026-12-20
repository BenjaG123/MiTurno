import 'configurator_flag_stub.dart'
    if (dart.library.js_interop) 'configurator_flag_web.dart' as impl;

/// Publica en la plataforma si el configurador/editor de jornada está visible.
///
/// `web/index.html` lo usa para ocultar el botón flotante de avisos mientras el
/// usuario configura o edita su jornada. En plataformas sin JavaScript no hace
/// nada.
void setConfiguratorOpenFlag(bool isOpen) =>
    impl.setConfiguratorOpenFlag(isOpen);
