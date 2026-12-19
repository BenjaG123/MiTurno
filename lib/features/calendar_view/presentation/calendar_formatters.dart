import '../../schedule_generator/domain/calendar_date.dart';
import '../../schedule_generator/domain/shift_day_type.dart';

const List<String> _monthNames = <String>[
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const List<String> _weekdayNames = <String>[
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const List<String> _weekdayShortLabels = <String>[
  'L',
  'M',
  'X',
  'J',
  'V',
  'S',
  'D',
];

/// Devuelve el nombre en minúsculas del mes [month] (1 = enero).
String monthName(int month) {
  if (month < 1 || month > 12) {
    throw ArgumentError.value(
      month,
      'month',
      'El mes debe estar entre 1 y 12',
    );
  }
  return _monthNames[month - 1];
}

/// Devuelve el título de mes capitalizado, por ejemplo `Diciembre de 2026`.
String formatMonthTitle(int year, int month) {
  final name = monthName(month);
  final capitalized = '${name[0].toUpperCase()}${name.substring(1)}';
  return '$capitalized de $year';
}

/// Devuelve la letra corta del día de la semana [weekday] (1 = lunes).
String weekdayShortLabel(int weekday) {
  if (weekday < 1 || weekday > 7) {
    throw ArgumentError.value(
      weekday,
      'weekday',
      'El día de la semana debe estar entre 1 y 7',
    );
  }
  return _weekdayShortLabels[weekday - 1];
}

/// Formatea [date] como fecha larga en español, por ejemplo
/// `jueves, 3 de diciembre de 2026`.
String formatLongDate(DateTime date) {
  final normalized = normalizeToUtcDate(date);
  final weekday = _weekdayNames[normalized.weekday - 1];
  return '$weekday, ${normalized.day} de '
      '${monthName(normalized.month)} de ${normalized.year}';
}

/// Devuelve la etiqueta legible del tipo de día [type].
String dayTypeLabel(ShiftDayType type) {
  switch (type) {
    case ShiftDayType.work:
      return 'Trabajo';
    case ShiftDayType.rest:
      return 'Descanso';
    case ShiftDayType.custom:
      return 'Personalizado';
  }
}
