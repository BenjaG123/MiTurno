import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/shift_theme.dart';
import '../../notification_settings/presentation/notification_settings_screen.dart';
import '../../schedule_generator/domain/shift_pattern.dart';
import '../../schedule_generator/presentation/pattern_configurator_screen.dart';
import '../../schedule_generator/presentation/schedule_controller.dart';
import 'calendar_formatters.dart';
import 'day_detail_sheet.dart';
import 'month_calendar_view.dart';
import 'year_calendar_view.dart';

/// Pantalla principal del calendario de turnos.
class CalendarScreen extends StatelessWidget {
  /// Crea la pantalla con el controlador de estado indicado.
  const CalendarScreen({
    super.key,
    required this.controller,
    this.clock = DateTime.now,
  });

  /// Controlador de estado de la agenda.
  final ScheduleController controller;

  /// Reloj inyectable para fijar la fecha actual en pruebas.
  final DateTime Function() clock;

  Future<void> _openEditor(BuildContext context, ShiftPattern pattern) async {
    final navigator = Navigator.of(context);
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      builder: (context) => PatternConfiguratorScreen(
        initialPattern: pattern,
        clock: clock,
        onCancel: () => navigator.pop(),
        onSave: (updated) async {
          await controller.saveActivePattern(updated);
          if (route.isCurrent) {
            navigator.pop();
          }
        },
      ),
    );
    await navigator.push<void>(route);
  }

  /// Abre la pantalla de preferencias de notificaciones.
  ///
  /// No hace nada si el controlador no tiene coordinador asociado.
  void _openNotificationSettings(BuildContext context) {
    final coordinator = controller.notifications;
    if (coordinator == null) {
      return;
    }
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => NotificationSettingsScreen(
            coordinator: coordinator,
          ),
        ),
      ),
    );
  }

  /// Tarjeta con el estado efectivo de hoy y el próximo cambio del ciclo.
  Widget _buildTodayStatusCard(BuildContext context, ShiftTheme shiftTheme) {
    final status = controller.todayStatus;
    if (status == null) {
      return const SizedBox.shrink();
    }
    final tokens = shiftTheme.forType(status.type);
    final nextChange = controller.nextCycleChange;
    final nextChangeLabel = nextChange == null
        ? 'Sin cambios previstos en el horizonte'
        : 'Próximo cambio: ${formatLongDate(nextChange.date)} · '
            '${shiftTheme.forType(nextChange.type).label}';

    return Card(
      key: const Key('today-status-card'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Hoy',
                  key: const Key('today-status-title'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  formatLongDate(controller.today),
                  key: const Key('today-status-date'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: tokens.background,
                  foregroundColor: tokens.foreground,
                  child: Icon(tokens.icon, size: 18),
                ),
                const SizedBox(width: 8),
                Text(
                  tokens.label,
                  key: const Key('today-status-type'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (status.isOverride) ...[
                  const SizedBox(width: 8),
                  Icon(
                    shiftTheme.overrideIcon,
                    size: 16,
                    color: shiftTheme.overrideColor,
                  ),
                  const SizedBox(width: 4),
                  const Text('Excepción manual'),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              nextChangeLabel,
              key: const Key('today-next-change'),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('go-today-button'),
                onPressed: controller.goToToday,
                icon: const Icon(Icons.today),
                label: const Text('Hoy'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final pattern = controller.pattern;
        final isYearView = controller.isYearView;
        final grid = controller.visibleMonthGrid;
        final shiftTheme = shiftThemeOf(context);
        return Scaffold(
          key: const Key('calendar-screen'),
          appBar: AppBar(
            title: Text(
              pattern == null ? 'MiTurno' : 'MiTurno · ${pattern.name}',
            ),
            actions: [
              IconButton(
                key: const Key('notification-settings-button'),
                tooltip: 'Notificaciones',
                onPressed: controller.notifications == null
                    ? null
                    : () => _openNotificationSettings(context),
                icon: const Icon(Icons.notifications_outlined),
              ),
              IconButton(
                key: const Key('toggle-view-button'),
                tooltip: isYearView ? 'Ver mes' : 'Ver año',
                onPressed: controller.toggleYearView,
                icon: Icon(
                  isYearView ? Icons.calendar_view_month : Icons.grid_view,
                ),
              ),
              IconButton(
                key: const Key('edit-pattern-button'),
                tooltip: 'Editar jornada',
                onPressed: pattern == null
                    ? null
                    : () => _openEditor(context, pattern),
                icon: const Icon(Icons.edit),
              ),
            ],
          ),
          body: pattern == null
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTodayStatusCard(context, shiftTheme),
                    Expanded(
                      child: isYearView
                          ? YearCalendarView(
                              year: controller.visibleMonth.year,
                              months: controller.visibleYearMonths,
                              selectedMonth: controller.visibleMonth.month,
                              onPreviousYear: controller.showPreviousYear,
                              onNextYear: controller.showNextYear,
                              onMonthTap: (month) => controller.goToMonth(
                                controller.visibleMonth.year,
                                month,
                              ),
                            )
                          : grid == null
                              ? const SizedBox.shrink()
                              : SingleChildScrollView(
                                  padding: const EdgeInsets.all(16),
                                  child: MonthCalendarView(
                                    grid: grid,
                                    today: controller.today,
                                    onPreviousMonth:
                                        controller.showPreviousMonth,
                                    onNextMonth: controller.showNextMonth,
                                    onDayTap: (day) => showDayDetailSheet(
                                      context,
                                      controller: controller,
                                      date: day.date,
                                    ),
                                  ),
                                ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
