import 'package:flutter/material.dart';

import '../../../app/shift_theme.dart';
import '../domain/month_schedule.dart';
import 'calendar_formatters.dart';

/// Vista anual compacta con los 12 meses de un año.
class YearCalendarView extends StatelessWidget {
  /// Crea la vista anual con los meses y callbacks indicados.
  const YearCalendarView({
    super.key,
    required this.year,
    required this.months,
    required this.onPreviousYear,
    required this.onNextYear,
    required this.onMonthTap,
    this.selectedMonth,
  });

  /// Año representado.
  final int year;

  /// Rejillas de los meses del año.
  final List<MonthGrid> months;

  /// Acción para mostrar el año anterior.
  final VoidCallback onPreviousYear;

  /// Acción para mostrar el año siguiente.
  final VoidCallback onNextYear;

  /// Acción al pulsar un mes.
  final ValueChanged<int> onMonthTap;

  /// Mes seleccionado actualmente, si lo hay.
  final int? selectedMonth;

  @override
  Widget build(BuildContext context) {
    final shiftTheme = shiftThemeOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('year-previous'),
                tooltip: 'Año anterior',
                onPressed: onPreviousYear,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '$year',
                  key: const Key('year-title'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                key: const Key('year-next'),
                tooltip: 'Año siguiente',
                onPressed: onNextYear,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 12.0;
              final cardWidth = (constraints.maxWidth - spacing * 2) / 3;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final grid in months)
                    SizedBox(
                      width: cardWidth,
                      child: _MonthCard(
                        grid: grid,
                        shiftTheme: shiftTheme,
                        selected: selectedMonth == grid.month,
                        onTap: () => onMonthTap(grid.month),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.grid,
    required this.shiftTheme,
    required this.selected,
    required this.onTap,
  });

  final MonthGrid grid;
  final ShiftTheme shiftTheme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary = grid.summary;
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: 'Ver ${monthName(grid.month)} de ${grid.year}, '
            '${summary.workDays} días de trabajo, '
            '${summary.overrideDays} excepciones',
        child: InkWell(
          key: Key('year-month-${grid.month}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          mouseCursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        monthName(grid.month),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (summary.overrideDays > 0)
                      Icon(
                        shiftTheme.overrideIcon,
                        size: 14,
                        color: shiftTheme.overrideColor,
                      ),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'T ${summary.workDays} · D ${summary.restDays} · '
                  'P ${summary.customDays}',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 6,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Row(
                      children: [
                        Expanded(
                          flex: summary.workDays,
                          child: Container(color: shiftTheme.work.background),
                        ),
                        Expanded(
                          flex: summary.restDays,
                          child: Container(color: shiftTheme.rest.background),
                        ),
                        Expanded(
                          flex: summary.customDays,
                          child: Container(color: shiftTheme.custom.background),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Excep: ${summary.overrideDays}',
                  key: Key('year-month-${grid.month}-overrides'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
