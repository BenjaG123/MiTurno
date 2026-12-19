import '../../schedule_generator/domain/calendar_date.dart';
import '../../schedule_generator/domain/scheduled_day.dart';
import '../../schedule_generator/domain/shift_day_type.dart';

/// Hitos del ciclo minero que pueden avisarse un día concreto.
///
/// El valor de [priority] define la regla acordada para ciclos cortos: menor
/// valor gana cuando varios hitos caen en el mismo día (Inicio > Último día >
/// Dos días antes de subir > Dos días antes de la bajada > Mitad de turno).
/// [idSuffix] reserva los sufijos 3..7 de ID, separados de los avisos de
/// víspera (1) e inicio de descanso (2).
enum MineCycleMilestone {
  workStart(
    priority: 0,
    idSuffix: 3,
    title: 'Inicio de jornada',
    message:
        '💪 ¡Comienza un nuevo turno! Mucho ánimo, energía y éxito en este '
        'nuevo ciclo. ¡Vamos con todo!',
  ),
  workEnd(
    priority: 1,
    idSuffix: 4,
    title: 'Último día de turno',
    message:
        '🎉 ¡Al fin llegó el último día! Mucho ánimo para cerrar este turno. '
        '¡Pronto toca disfrutar el descanso junto a tu familia y amigos!',
  ),
  twoDaysBeforeAscent(
    priority: 2,
    idSuffix: 5,
    title: 'Pronto vuelve el turno',
    message:
        '⏰ ¡Se acerca un nuevo turno! Recuerda organizar tus cosas, preparar '
        'tu equipaje y descansar. ¡Que tengas una excelente subida!',
  ),
  twoDaysBeforeDescent(
    priority: 3,
    idSuffix: 6,
    title: 'Cerca de la bajada',
    message:
        '🏁 ¡Ya se acerca la bajada! ¿Tienes todo coordinado para cerrar tu '
        'turno y regresar tranquilo a casa?',
  ),
  workMidpoint(
    priority: 4,
    idSuffix: 7,
    title: 'Mitad del turno',
    message:
        '🍊 ¡Se partió la naranja! Ya estamos en la mitad del turno. '
        '¡Ánimo, que cada día falta menos!',
  );

  const MineCycleMilestone({
    required this.priority,
    required this.idSuffix,
    required this.title,
    required this.message,
  });

  /// Orden de precedencia entre hitos (menor gana).
  final int priority;

  /// Sufijo del identificador de notificación para este hito.
  final int idSuffix;

  /// Título corto del aviso.
  final String title;

  /// Texto exacto del cuerpo del aviso.
  final String message;
}

/// Calcula el hito minero correspondiente a cada día de [days].
///
/// [days] debe ser un rango contiguo de días **efectivos** (con las
/// excepciones ya aplicadas) que incluya contexto anterior y posterior a la
/// ventana que se va a notificar; así se pueden detectar los bordes reales de
/// los bloques de trabajo y descanso, aunque un `ShiftOverride` los haya
/// movido. El resultado se indexa por `YYYY-MM-DD` y contiene como máximo un
/// hito por día, el de mayor prioridad.
Map<String, MineCycleMilestone> computeMineCycleMilestones(
  List<ScheduledDay> days,
) {
  final milestones = <String, MineCycleMilestone>{};
  if (days.isEmpty) {
    return Map<String, MineCycleMilestone>.unmodifiable(milestones);
  }

  bool isWork(int index) => days[index].type == ShiftDayType.work;

  for (var index = 0; index < days.length; index++) {
    MineCycleMilestone? winner;

    void consider(MineCycleMilestone candidate) {
      if (winner == null || candidate.priority < winner!.priority) {
        winner = candidate;
      }
    }

    if (isWork(index)) {
      var start = index;
      while (start > 0 && isWork(start - 1)) {
        start--;
      }
      var end = index;
      while (end < days.length - 1 && isWork(end + 1)) {
        end++;
      }
      final blockLength = end - start + 1;

      if (index == start) {
        consider(MineCycleMilestone.workStart);
      }
      if (index == end) {
        consider(MineCycleMilestone.workEnd);
      }
      if (blockLength >= 4) {
        // `floor(L / 2)` se interpreta como número de día dentro del bloque
        // (1..L): el día 2 de un bloque de 4 también es el "dos días antes de
        // la bajada", y la prioridad resuelve la colisión.
        if (index == start + blockLength ~/ 2 - 1) {
          consider(MineCycleMilestone.workMidpoint);
        }
        if (index == start + blockLength - 3) {
          consider(MineCycleMilestone.twoDaysBeforeDescent);
        }
      }
    } else if (days[index].type == ShiftDayType.rest &&
        index + 2 < days.length &&
        days[index + 1].type == ShiftDayType.rest &&
        isWork(index + 2)) {
      // Sólo el día que queda a dos jornadas del primer trabajo del bloque
      // siguiente: sin la segunda condición, todos los días de descanso
      // inmediatamente anteriores al trabajo también caerían en el mismo hito.
      consider(MineCycleMilestone.twoDaysBeforeAscent);
    }

    final milestone = winner;
    if (milestone != null) {
      milestones[formatCalendarDate(days[index].date)] = milestone;
    }
  }

  return Map<String, MineCycleMilestone>.unmodifiable(milestones);
}
