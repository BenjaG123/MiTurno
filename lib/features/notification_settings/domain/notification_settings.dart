/// Preferencias de recordatorios locales de MiTurno.
///
/// Es Dart puro e inmutable. La configuración por defecto mantiene las
/// notificaciones desactivadas hasta que el usuario las active de forma
/// explícita, pero deja preparados los avisos de víspera de trabajo y de
/// inicio de descanso a las 20:00, los hitos del ciclo minero y las frases
/// motivacionales en días de trabajo sin hito.
class NotificationSettings {
  /// Crea unas preferencias de notificaciones.
  ///
  /// [reminderHour] debe estar entre 0 y 23 y [reminderMinute] entre 0 y 59;
  /// en modo debug se comprueba con `assert`.
  const NotificationSettings({
    this.enabled = false,
    this.notifyWorkEve = true,
    this.notifyRestStart = true,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    this.muteOnRestDays = false,
    this.notifyMotivationalQuotes = true,
  })  : assert(
          reminderHour >= 0 && reminderHour <= 23,
          'reminderHour debe estar entre 0 y 23',
        ),
        assert(
          reminderMinute >= 0 && reminderMinute <= 59,
          'reminderMinute debe estar entre 0 y 59',
        );

  /// Indica si los recordatorios están activados.
  final bool enabled;

  /// Indica si se avisa la víspera de un día de trabajo.
  final bool notifyWorkEve;

  /// Indica si se avisa del inicio de un periodo de descanso.
  final bool notifyRestStart;

  /// Hora local (0..23) a la que se muestran los recordatorios.
  final int reminderHour;

  /// Minuto local (0..59) al que se muestran los recordatorios.
  final int reminderMinute;

  /// Indica si se silencian los recordatorios en días de descanso.
  final bool muteOnRestDays;

  /// Indica si se envían frases motivacionales en días de trabajo sin hito.
  ///
  /// Por defecto está activo: los hitos del ciclo se programan siempre que el
  /// planificador esté configurado para ellos y las frases cubren el resto de
  /// días de trabajo.
  final bool notifyMotivationalQuotes;

  /// Devuelve una copia con los campos indicados reemplazados.
  NotificationSettings copyWith({
    bool? enabled,
    bool? notifyWorkEve,
    bool? notifyRestStart,
    int? reminderHour,
    int? reminderMinute,
    bool? muteOnRestDays,
    bool? notifyMotivationalQuotes,
  }) {
    return NotificationSettings(
      enabled: enabled ?? this.enabled,
      notifyWorkEve: notifyWorkEve ?? this.notifyWorkEve,
      notifyRestStart: notifyRestStart ?? this.notifyRestStart,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      muteOnRestDays: muteOnRestDays ?? this.muteOnRestDays,
      notifyMotivationalQuotes:
          notifyMotivationalQuotes ?? this.notifyMotivationalQuotes,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NotificationSettings &&
        other.enabled == enabled &&
        other.notifyWorkEve == notifyWorkEve &&
        other.notifyRestStart == notifyRestStart &&
        other.reminderHour == reminderHour &&
        other.reminderMinute == reminderMinute &&
        other.muteOnRestDays == muteOnRestDays &&
        other.notifyMotivationalQuotes == notifyMotivationalQuotes;
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        notifyWorkEve,
        notifyRestStart,
        reminderHour,
        reminderMinute,
        muteOnRestDays,
        notifyMotivationalQuotes,
      );

  @override
  String toString() {
    return 'NotificationSettings(enabled: $enabled, '
        'notifyWorkEve: $notifyWorkEve, notifyRestStart: $notifyRestStart, '
        'reminderHour: $reminderHour, reminderMinute: $reminderMinute, '
        'muteOnRestDays: $muteOnRestDays, '
        'notifyMotivationalQuotes: $notifyMotivationalQuotes)';
  }
}
