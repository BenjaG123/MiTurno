/// Utilidades de fecha para el generador de jornadas.
///
/// Todo el dominio trabaja con fechas de calendario (año, mes y día) sin
/// hora ni zona horaria. Normalizar a medianoche UTC evita desfases por
/// cambios de hora (DST) al calcular diferencias de días.
library;

/// Devuelve la medianoche UTC del mismo día de calendario que [date].
///
/// Toma los componentes `year`, `month` y `day` tal como los expone [date]
/// (sin conversión de zona horaria) y construye un [DateTime] en UTC.
DateTime normalizeToUtcDate(DateTime date) {
  return DateTime.utc(date.year, date.month, date.day);
}

/// Formatea [date] como `YYYY-MM-DD` a partir de su fecha normalizada.
///
/// El mes y el día se rellenan con ceros a la izquierda. El resultado es
/// estable para cualquier hora o zona horaria del [DateTime] de entrada.
String formatCalendarDate(DateTime date) {
  final normalized = normalizeToUtcDate(date);
  final year = normalized.year.toString().padLeft(4, '0');
  final month = normalized.month.toString().padLeft(2, '0');
  final day = normalized.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
