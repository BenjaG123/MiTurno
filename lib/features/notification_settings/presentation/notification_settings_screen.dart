import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/platform/configurator_flag.dart';
import '../domain/notification_coordinator.dart';
import '../domain/notification_settings.dart';

/// Pantalla de preferencias de recordatorios locales de turno.
///
/// Escucha al [NotificationCoordinator] recibido mediante [AnimatedBuilder]:
/// no crea ni destruye el coordinador (lo posee `AppDependencies`/la app), solo
/// dispara la carga inicial en `initState` y persiste cada cambio a través de
/// [NotificationCoordinator.updateSettings].
///
/// Estados cubiertos:
///
/// - Carga: [LinearProgressIndicator] con clave `notification-settings-loading`.
/// - Error de carga: aviso con clave `notification-settings-load-error`
///   mientras se muestran los valores por defecto.
/// - Error de guardado: `SnackBar` con
///   «No se pudieron guardar las preferencias» y sin cambiar el valor visible.
/// - Vacío de permiso: estado `notDetermined` y botón para solicitarlo.
class NotificationSettingsScreen extends StatefulWidget {
  /// Crea la pantalla con el coordinador de notificaciones indicado.
  const NotificationSettingsScreen({
    super.key,
    required this.coordinator,
  });

  /// Coordinador de preferencias y programación de avisos.
  ///
  /// La pantalla no lo libera: su ciclo de vida pertenece a la aplicación.
  final NotificationCoordinator coordinator;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    // Solo con esta pantalla visible se muestra el botón flotante de avisos.
    setNotificationsScreenOpenFlag(true);
    // Carga no bloqueante: el coordinador nunca lanza y notifica al terminar.
    unawaited(_loadInitialState());
  }

  @override
  void dispose() {
    setNotificationsScreenOpenFlag(false);
    super.dispose();
  }

  /// Carga las preferencias y refresca el permiso conocido.
  ///
  /// [NotificationCoordinator.load] ya consulta permiso y diagnósticos; se
  /// vuelve a refrescar para reflejar cambios hechos en los ajustes del
  /// sistema mientras la pantalla estaba abierta.
  Future<void> _loadInitialState() async {
    await widget.coordinator.load();
    await widget.coordinator.refreshPermission();
  }

  /// Guarda [next] mostrando un aviso si el repositorio falla.
  ///
  /// [NotificationCoordinator.updateSettings] propaga los errores de guardado
  /// manteniendo las preferencias anteriores; aquí se capturan para no romper
  /// la interfaz y se informa al usuario con un `SnackBar`.
  Future<void> _persistSettings(NotificationSettings next) async {
    try {
      await widget.coordinator.updateSettings(next);
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudieron guardar las preferencias'),
        ),
      );
    }
  }

  /// Lanza el guardado de [next] sin bloquear el callback del control.
  void _save(NotificationSettings next) {
    unawaited(_persistSettings(next));
  }

  /// Solicita el permiso de notificaciones; el coordinador nunca lanza.
  void _requestPermission() {
    unawaited(widget.coordinator.requestPermission());
  }

  /// Formatea [hour] y [minute] como `HH:mm`.
  String _formatTime(int hour, int minute) {
    final paddedHour = hour.toString().padLeft(2, '0');
    final paddedMinute = minute.toString().padLeft(2, '0');
    return '$paddedHour:$paddedMinute';
  }

  /// Texto de la sección de permiso según [status].
  String _permissionMessage(NotificationPermissionStatus status) {
    switch (status) {
      case NotificationPermissionStatus.granted:
        return 'Permiso de notificaciones concedido';
      case NotificationPermissionStatus.denied:
        return 'Permiso de notificaciones denegado. Actívalo en los ajustes '
            'del sistema para recibir avisos.';
      case NotificationPermissionStatus.notDetermined:
        return 'Permiso de notificaciones no solicitado';
    }
  }

  /// Construye el selector de hora con dos desplegables de 0..23 y 0..59.
  Widget _buildTimeSelector(NotificationSettings settings) {
    return Row(
      children: [
        Semantics(
          label: 'Hora del aviso',
          container: true,
          child: DropdownButton<int>(
            key: const Key('reminder-hour-dropdown'),
            value: settings.reminderHour,
            items: [
              for (var hour = 0; hour < 24; hour++)
                DropdownMenuItem<int>(
                  value: hour,
                  child: Text(hour.toString().padLeft(2, '0')),
                ),
            ],
            onChanged: (hour) {
              if (hour == null) {
                return;
              }
              _save(settings.copyWith(reminderHour: hour));
            },
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(':'),
        ),
        Semantics(
          label: 'Minuto del aviso',
          container: true,
          child: DropdownButton<int>(
            key: const Key('reminder-minute-dropdown'),
            value: settings.reminderMinute,
            items: [
              for (var minute = 0; minute < 60; minute++)
                DropdownMenuItem<int>(
                  value: minute,
                  child: Text(minute.toString().padLeft(2, '0')),
                ),
            ],
            onChanged: (minute) {
              if (minute == null) {
                return;
              }
              _save(settings.copyWith(reminderMinute: minute));
            },
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            key: const Key('reminder-time-summary'),
            _formatTime(settings.reminderHour, settings.reminderMinute),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.coordinator,
      builder: (context, _) {
        final coordinator = widget.coordinator;
        final settings = coordinator.settings;
        final permission = coordinator.permission;
        final scheduledCount = coordinator.diagnostics?.scheduledCount;
        final theme = Theme.of(context);
        return Scaffold(
          key: const Key('notification-settings-screen'),
          appBar: AppBar(title: const Text('Notificaciones')),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (coordinator.isLoading)
                const LinearProgressIndicator(
                  key: Key('notification-settings-loading'),
                ),
              if (coordinator.loadError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    key: const Key('notification-settings-load-error'),
                    'No se pudieron cargar las preferencias guardadas. '
                    'Se muestran los valores por defecto.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              SwitchListTile(
                key: const Key('notifications-enabled-switch'),
                title: const Text('Recordatorios de turno'),
                subtitle: const Text('Avisos locales antes de tus turnos'),
                value: settings.enabled,
                onChanged: (value) {
                  _save(settings.copyWith(enabled: value));
                },
              ),
              SwitchListTile(
                key: const Key('notify-work-eve-switch'),
                title: const Text('Víspera de trabajo'),
                value: settings.notifyWorkEve,
                onChanged: (value) {
                  _save(settings.copyWith(notifyWorkEve: value));
                },
              ),
              SwitchListTile(
                key: const Key('notify-rest-start-switch'),
                title: const Text('Inicio de descanso'),
                value: settings.notifyRestStart,
                onChanged: (value) {
                  _save(settings.copyWith(notifyRestStart: value));
                },
              ),
              SwitchListTile(
                key: const Key('mute-on-rest-days-switch'),
                title: const Text('Silenciar en días de descanso'),
                value: settings.muteOnRestDays,
                onChanged: (value) {
                  _save(settings.copyWith(muteOnRestDays: value));
                },
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'Hora del aviso',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildTimeSelector(settings),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'Permiso',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  key: const Key('permission-status'),
                  _permissionMessage(permission),
                ),
              ),
              if (permission != NotificationPermissionStatus.granted)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton(
                      key: const Key('request-permission-button'),
                      onPressed: _requestPermission,
                      child: const Text('Solicitar permiso'),
                    ),
                  ),
                ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  key: const Key('cycle-milestones-info'),
                  'Los avisos incluyen los hitos del ciclo minero: inicio de '
                  'turno, mitad, bajada, último día y regreso. En los días de '
                  'trabajo sin hito se muestran frases motivacionales.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              SwitchListTile(
                key: const Key('notify-motivational-quotes-switch'),
                title: const Text('Frases motivacionales'),
                subtitle: const Text('Mensajes de ánimo en días sin hitos'),
                value: settings.notifyMotivationalQuotes,
                onChanged: (value) {
                  _save(settings.copyWith(notifyMotivationalQuotes: value));
                },
              ),
              if (scheduledCount != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Text(
                    key: const Key('scheduled-count'),
                    'Avisos programados: $scheduledCount',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
