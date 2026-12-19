import 'package:flutter/material.dart';

import '../../../app/shift_theme.dart';
import '../../schedule_generator/domain/calendar_date.dart';
import '../../schedule_generator/domain/scheduled_day.dart';
import '../domain/month_schedule.dart';
import 'calendar_formatters.dart';

/// Vista mensual del calendario de turnos.
class MonthCalendarView extends StatelessWidget {
  /// Crea la vista mensual con la rejilla y los callbacks indicados.
  const MonthCalendarView({
    super.key,
    required this.grid,
    required this.today,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDayTap,
  });

  /// Rejilla del mes a representar.
  final MonthGrid grid;

  /// Fecha actual normalizada, para resaltar su celda.
  final DateTime today;

  /// Acción para mostrar el mes anterior.
  final VoidCallback onPreviousMonth;

  /// Acción para mostrar el mes siguiente.
  final VoidCallback onNextMonth;

  /// Acción al pulsar un día.
  final ValueChanged<ScheduledDay> onDayTap;

  @override
  Widget build(BuildContext context) {
    final shiftTheme = shiftThemeOf(context);
    final summary = grid.summary;
    final todayKey = formatCalendarDate(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('previous-month-button'),
              tooltip: 'Mes anterior',
              onPressed: onPreviousMonth,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                formatMonthTitle(grid.year, grid.month),
                key: const Key('month-title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              key: const Key('next-month-button'),
              tooltip: 'Mes siguiente',
              onPressed: onNextMonth,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _SummaryChip(
              labelKey: const Key('month-summary-work'),
              label: 'Trabajo: ${summary.workDays}',
              icon: shiftTheme.work.icon,
              color: shiftTheme.work.background,
              foreground: shiftTheme.work.foreground,
            ),
            _SummaryChip(
              labelKey: const Key('month-summary-rest'),
              label: 'Descanso: ${summary.restDays}',
              icon: shiftTheme.rest.icon,
              color: shiftTheme.rest.background,
              foreground: shiftTheme.rest.foreground,
            ),
            _SummaryChip(
              labelKey: const Key('month-summary-custom'),
              label: 'Personalizado: ${summary.customDays}',
              icon: shiftTheme.custom.icon,
              color: shiftTheme.custom.background,
              foreground: shiftTheme.custom.foreground,
            ),
            _SummaryChip(
              labelKey: const Key('month-summary-overrides'),
              label: 'Excepciones: ${summary.overrideDays}',
              icon: shiftTheme.overrideIcon,
              color: shiftTheme.overrideColor,
              foreground: Colors.white,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _LegendItem(
              tokens: shiftTheme.work,
              labelKey: const Key('legend-work'),
            ),
            _LegendItem(
              tokens: shiftTheme.rest,
              labelKey: const Key('legend-rest'),
            ),
            _LegendItem(
              tokens: shiftTheme.custom,
              labelKey: const Key('legend-custom'),
            ),
            _OverrideLegendItem(shiftTheme: shiftTheme),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var weekday = 1; weekday <= 7; weekday++)
              Expanded(
                child: Center(
                  child: Text(
                    weekdayShortLabel(weekday),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            mainAxisExtent: 56,
          ),
          itemCount: grid.weekCount * 7,
          itemBuilder: (context, index) {
            final day = grid.dayAtCell(index);
            if (day == null) {
              return const SizedBox.shrink();
            }
            final dateKey = formatCalendarDate(day.date);
            final tokens = shiftTheme.forType(day.type);
            final isToday = dateKey == todayKey;
            final semanticsLabel = <String>[
              if (isToday) 'Hoy',
              tokens.label,
              if (day.isOverride) 'Excepción manual',
              formatLongDate(day.date),
            ].join(', ');
            return Semantics(
              container: true,
              label: semanticsLabel,
              child: Container(
                padding: isToday ? const EdgeInsets.all(2) : EdgeInsets.zero,
                decoration: BoxDecoration(
                  color: isToday ? shiftTheme.todaySurface : null,
                  border: isToday
                      ? Border.all(color: shiftTheme.todayBorder, width: 2)
                      : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Material(
                  color: tokens.background,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: day.isOverride
                        ? BorderSide(
                            color: shiftTheme.overrideColor,
                            width: 3,
                          )
                        : BorderSide(color: tokens.border),
                  ),
                  child: InkWell(
                    key: Key('calendar-day-$dateKey'),
                    onTap: () => onDayTap(day),
                    child: Stack(
                      children: [
                        Center(
                          child: Text(
                            '${day.date.day}',
                            style: TextStyle(
                              color: tokens.foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          bottom: 2,
                          child: Icon(
                            tokens.icon,
                            key: Key('day-type-$dateKey'),
                            size: 13,
                            color: tokens.foreground,
                          ),
                        ),
                        if (day.isOverride)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Icon(
                              shiftTheme.overrideIcon,
                              key: Key('override-mark-$dateKey'),
                              size: 14,
                              color: shiftTheme.overrideColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.labelKey,
    required this.label,
    required this.icon,
    required this.color,
    required this.foreground,
  });

  final Key labelKey;
  final String label;
  final IconData icon;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: CircleAvatar(
        backgroundColor: color,
        foregroundColor: foreground,
        child: Icon(icon, size: 14),
      ),
      label: Text(label, key: labelKey),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.tokens,
    required this.labelKey,
  });

  final ShiftDayTokens tokens;
  final Key labelKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: tokens.background,
            border: Border.all(color: tokens.border),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(tokens.icon, size: 11, color: tokens.foreground),
        ),
        const SizedBox(width: 4),
        Text(tokens.label, key: labelKey),
      ],
    );
  }
}

class _OverrideLegendItem extends StatelessWidget {
  const _OverrideLegendItem({required this.shiftTheme});

  final ShiftTheme shiftTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            border: Border.all(color: shiftTheme.overrideColor, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(
            shiftTheme.overrideIcon,
            size: 11,
            color: shiftTheme.overrideColor,
          ),
        ),
        const SizedBox(width: 4),
        const Text('Excepción', key: Key('legend-override')),
      ],
    );
  }
}
