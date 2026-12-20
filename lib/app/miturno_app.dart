import 'dart:async';

import 'package:flutter/material.dart';

import '../core/platform/configurator_flag.dart';
import '../features/calendar_view/presentation/calendar_screen.dart';
import '../features/schedule_generator/presentation/pattern_configurator_screen.dart';
import '../features/schedule_generator/presentation/schedule_controller.dart';
import 'app_dependencies.dart';
import 'shift_theme.dart';

/// Raíz de la aplicación MiTurno.
class MiturnoApp extends StatefulWidget {
  /// Crea la aplicación con las dependencias y el mes inicial indicados.
  const MiturnoApp({
    super.key,
    required this.dependencies,
    this.initialMonth,
    this.clock = DateTime.now,
  });

  /// Dependencias usadas por la aplicación.
  final AppDependencies dependencies;

  /// Mes que se muestra inicialmente, opcional para pruebas.
  final DateTime? initialMonth;

  /// Reloj inyectable para fijar la fecha actual en pruebas.
  final DateTime Function() clock;

  @override
  State<MiturnoApp> createState() => _MiturnoAppState();
}

class _MiturnoAppState extends State<MiturnoApp> {
  late final ScheduleController _controller;

  @override
  void initState() {
    super.initState();
    // Un flag residual de una sesión anterior no debe ocultar el botón de
    // avisos: el configurador lo volverá a marcar si se muestra.
    setConfiguratorOpenFlag(false);
    setNotificationsScreenOpenFlag(false);
    _controller = ScheduleController(
      patternRepository: widget.dependencies.patternRepository,
      overrideRepository: widget.dependencies.overrideRepository,
      calculator: widget.dependencies.calculator,
      initialMonth: widget.initialMonth,
      notifications: widget.dependencies.notificationCoordinator,
      clock: widget.clock,
    );
    unawaited(_controller.initialize());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MiTurno',
      debugShowCheckedModeBanner: false,
      theme: buildMiturnoTheme(Brightness.light),
      darkTheme: buildMiturnoTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isLoading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (_controller.loadError != null) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 48),
                      const SizedBox(height: 12),
                      const Text(
                        'No se pudieron cargar tus datos.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('retry-load-button'),
                        onPressed: () {
                          unawaited(_controller.initialize());
                        },
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final pattern = _controller.pattern;
          if (pattern == null) {
            return PatternConfiguratorScreen(
              onSave: _controller.saveActivePattern,
              clock: widget.clock,
            );
          }
          return CalendarScreen(
            controller: _controller,
            clock: widget.clock,
          );
        },
      ),
    );
  }
}
