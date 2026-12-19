import '../domain/notification_settings.dart';

/// Representación serializable de [NotificationSettings].
///
/// Traduce el modelo de dominio a un mapa JSON validado y viceversa. La
/// validación es estricta en los campos originales: todos son obligatorios,
/// los booleanos y enteros deben tener el tipo JSON exacto y la hora y el
/// minuto deben estar dentro de rango. Cualquier incumplimiento lanza
/// [FormatException]. `notifyMotivationalQuotes` es un campo opcional añadido
/// sin cambiar el esquema: si falta se asume `true` y sólo se escribe cuando
/// es `false`, para no alterar la serialización de las preferencias ya
/// guardadas.
class NotificationSettingsDto {
  const NotificationSettingsDto._({
    required this.enabled,
    required this.notifyWorkEve,
    required this.notifyRestStart,
    required this.reminderHour,
    required this.reminderMinute,
    required this.muteOnRestDays,
    required this.notifyMotivationalQuotes,
  });

  /// Construye el DTO a partir de unas preferencias de dominio.
  factory NotificationSettingsDto.fromDomain(NotificationSettings settings) {
    return NotificationSettingsDto._(
      enabled: settings.enabled,
      notifyWorkEve: settings.notifyWorkEve,
      notifyRestStart: settings.notifyRestStart,
      reminderHour: settings.reminderHour,
      reminderMinute: settings.reminderMinute,
      muteOnRestDays: settings.muteOnRestDays,
      notifyMotivationalQuotes: settings.notifyMotivationalQuotes,
    );
  }

  /// Construye el DTO validando estrictamente [json].
  ///
  /// Lanza [FormatException] si falta un campo, si un tipo no es exactamente
  /// `bool` o `int`, o si [reminderHour] o [reminderMinute] están fuera de
  /// rango.
  factory NotificationSettingsDto.fromJson(Map<String, Object?> json) {
    return NotificationSettingsDto._(
      enabled: _requireBool(json, 'enabled'),
      notifyWorkEve: _requireBool(json, 'notifyWorkEve'),
      notifyRestStart: _requireBool(json, 'notifyRestStart'),
      reminderHour: _requireIntInRange(json, 'reminderHour', 0, 23),
      reminderMinute: _requireIntInRange(json, 'reminderMinute', 0, 59),
      muteOnRestDays: _requireBool(json, 'muteOnRestDays'),
      notifyMotivationalQuotes:
          _optionalBool(json, 'notifyMotivationalQuotes', true),
    );
  }

  /// Indica si los recordatorios están activados.
  final bool enabled;

  /// Indica si se avisa la víspera de un día de trabajo.
  final bool notifyWorkEve;

  /// Indica si se avisa del inicio de un periodo de descanso.
  final bool notifyRestStart;

  /// Hora local (0..23) de los recordatorios.
  final int reminderHour;

  /// Minuto local (0..59) de los recordatorios.
  final int reminderMinute;

  /// Indica si se silencian los recordatorios en días de descanso.
  final bool muteOnRestDays;

  /// Indica si se envían frases en días de trabajo sin hito.
  final bool notifyMotivationalQuotes;

  /// Serializa el DTO a un mapa JSON listo para `jsonEncode`.
  ///
  /// El campo opcional se omite cuando conserva su valor por defecto para
  /// mantener el formato v1 de las preferencias existentes.
  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'enabled': enabled,
      'notifyWorkEve': notifyWorkEve,
      'notifyRestStart': notifyRestStart,
      'reminderHour': reminderHour,
      'reminderMinute': reminderMinute,
      'muteOnRestDays': muteOnRestDays,
    };
    if (!notifyMotivationalQuotes) {
      json['notifyMotivationalQuotes'] = false;
    }
    return json;
  }

  /// Reconstruye las preferencias de dominio.
  NotificationSettings toDomain() {
    return NotificationSettings(
      enabled: enabled,
      notifyWorkEve: notifyWorkEve,
      notifyRestStart: notifyRestStart,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
      muteOnRestDays: muteOnRestDays,
      notifyMotivationalQuotes: notifyMotivationalQuotes,
    );
  }

  static bool _optionalBool(
    Map<String, Object?> json,
    String field,
    bool defaultValue,
  ) {
    final value = json[field];
    if (value == null) {
      return defaultValue;
    }
    if (value is! bool) {
      throw FormatException('El campo "$field" debe ser booleano');
    }
    return value;
  }

  static bool _requireBool(Map<String, Object?> json, String field) {
    final value = json[field];
    if (value is! bool) {
      throw FormatException('El campo "$field" debe ser booleano');
    }
    return value;
  }

  static int _requireIntInRange(
    Map<String, Object?> json,
    String field,
    int min,
    int max,
  ) {
    final value = json[field];
    if (value is! int) {
      throw FormatException('El campo "$field" debe ser un número entero');
    }
    if (value < min || value > max) {
      throw FormatException(
        'El campo "$field" debe estar entre $min y $max',
      );
    }
    return value;
  }
}
