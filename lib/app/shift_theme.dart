import 'package:flutter/material.dart';

import '../features/schedule_generator/domain/shift_day_type.dart';

/// Tokens visuales para un tipo de día de la jornada.
@immutable
class ShiftDayTokens {
  /// Crea los tokens de un tipo de día.
  const ShiftDayTokens({
    required this.background,
    required this.foreground,
    required this.border,
    required this.icon,
    required this.label,
  });

  /// Color de fondo principal.
  final Color background;

  /// Color de texto/iconos sobre [background].
  final Color foreground;

  /// Color de borde o acento.
  final Color border;

  /// Icono representativo (accesibilidad no dependiente del color).
  final IconData icon;

  /// Etiqueta legible.
  final String label;
}

/// Tokens semánticos de jornada para el tema de la aplicación.
@immutable
class ShiftTheme extends ThemeExtension<ShiftTheme> {
  /// Crea el conjunto de tokens de jornada.
  const ShiftTheme({
    required this.work,
    required this.rest,
    required this.custom,
    required this.overrideColor,
    required this.overrideIcon,
    required this.todayBorder,
    required this.todaySurface,
  });

  /// Tokens para días de trabajo.
  final ShiftDayTokens work;

  /// Tokens para días de descanso.
  final ShiftDayTokens rest;

  /// Tokens para días personalizados.
  final ShiftDayTokens custom;

  /// Color de acento para excepciones manuales.
  final Color overrideColor;

  /// Icono de excepción manual.
  final IconData overrideIcon;

  /// Color del borde que marca el día actual.
  final Color todayBorder;

  /// Superficie suave para destacar el día actual.
  final Color todaySurface;

  /// Devuelve los tokens del [type] indicado.
  ShiftDayTokens forType(ShiftDayType type) {
    switch (type) {
      case ShiftDayType.work:
        return work;
      case ShiftDayType.rest:
        return rest;
      case ShiftDayType.custom:
        return custom;
    }
  }

  /// Tema claro por defecto.
  static ShiftTheme light(ColorScheme scheme) {
    return ShiftTheme(
      work: const ShiftDayTokens(
        background: Color(0xFF2F7D5C),
        foreground: Colors.white,
        border: Color(0xFF1F5C43),
        icon: Icons.work_outline,
        label: 'Trabajo',
      ),
      rest: const ShiftDayTokens(
        background: Color(0xFF3B6EA5),
        foreground: Colors.white,
        border: Color(0xFF2A4F78),
        icon: Icons.self_improvement_outlined,
        label: 'Descanso',
      ),
      custom: const ShiftDayTokens(
        background: Color(0xFF7A5EA8),
        foreground: Colors.white,
        border: Color(0xFF5A447D),
        icon: Icons.tune,
        label: 'Personalizado',
      ),
      overrideColor: const Color(0xFFE65100),
      overrideIcon: Icons.auto_awesome,
      todayBorder: scheme.primary,
      todaySurface: scheme.primaryContainer,
    );
  }

  /// Tema oscuro por defecto.
  static ShiftTheme dark(ColorScheme scheme) {
    return ShiftTheme(
      work: const ShiftDayTokens(
        background: Color(0xFF4FA882),
        foreground: Color(0xFF072117),
        border: Color(0xFF8ED0B0),
        icon: Icons.work_outline,
        label: 'Trabajo',
      ),
      rest: const ShiftDayTokens(
        background: Color(0xFF7BA7D7),
        foreground: Color(0xFF081A2D),
        border: Color(0xFFB7D5F2),
        icon: Icons.self_improvement_outlined,
        label: 'Descanso',
      ),
      custom: const ShiftDayTokens(
        background: Color(0xFFB89AE0),
        foreground: Color(0xFF1E102F),
        border: Color(0xFFD8C7F2),
        icon: Icons.tune,
        label: 'Personalizado',
      ),
      overrideColor: const Color(0xFFFFB74D),
      overrideIcon: Icons.auto_awesome,
      todayBorder: scheme.primary,
      todaySurface: scheme.primaryContainer,
    );
  }

  @override
  ShiftTheme copyWith({
    ShiftDayTokens? work,
    ShiftDayTokens? rest,
    ShiftDayTokens? custom,
    Color? overrideColor,
    IconData? overrideIcon,
    Color? todayBorder,
    Color? todaySurface,
  }) {
    return ShiftTheme(
      work: work ?? this.work,
      rest: rest ?? this.rest,
      custom: custom ?? this.custom,
      overrideColor: overrideColor ?? this.overrideColor,
      overrideIcon: overrideIcon ?? this.overrideIcon,
      todayBorder: todayBorder ?? this.todayBorder,
      todaySurface: todaySurface ?? this.todaySurface,
    );
  }

  @override
  ShiftTheme lerp(ThemeExtension<ShiftTheme>? other, double t) {
    if (other is! ShiftTheme) {
      return this;
    }
    return ShiftTheme(
      work: ShiftDayTokens(
        background: Color.lerp(work.background, other.work.background, t)!,
        foreground: Color.lerp(work.foreground, other.work.foreground, t)!,
        border: Color.lerp(work.border, other.work.border, t)!,
        icon: t < 0.5 ? work.icon : other.work.icon,
        label: t < 0.5 ? work.label : other.work.label,
      ),
      rest: ShiftDayTokens(
        background: Color.lerp(rest.background, other.rest.background, t)!,
        foreground: Color.lerp(rest.foreground, other.rest.foreground, t)!,
        border: Color.lerp(rest.border, other.rest.border, t)!,
        icon: t < 0.5 ? rest.icon : other.rest.icon,
        label: t < 0.5 ? rest.label : other.rest.label,
      ),
      custom: ShiftDayTokens(
        background: Color.lerp(custom.background, other.custom.background, t)!,
        foreground: Color.lerp(custom.foreground, other.custom.foreground, t)!,
        border: Color.lerp(custom.border, other.custom.border, t)!,
        icon: t < 0.5 ? custom.icon : other.custom.icon,
        label: t < 0.5 ? custom.label : other.custom.label,
      ),
      overrideColor: Color.lerp(overrideColor, other.overrideColor, t)!,
      overrideIcon: t < 0.5 ? overrideIcon : other.overrideIcon,
      todayBorder: Color.lerp(todayBorder, other.todayBorder, t)!,
      todaySurface: Color.lerp(todaySurface, other.todaySurface, t)!,
    );
  }
}

/// Construye el [ThemeData] de MiTurno para el [brightness] indicado.
ThemeData buildMiturnoTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2F7D6D),
    brightness: brightness,
  );
  final shiftTheme = brightness == Brightness.dark
      ? ShiftTheme.dark(scheme)
      : ShiftTheme.light(scheme);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    extensions: <ThemeExtension<dynamic>>[shiftTheme],
    appBarTheme: const AppBarTheme(centerTitle: false),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}

/// Obtiene los tokens de jornada desde el [context].
ShiftTheme shiftThemeOf(BuildContext context) {
  final theme = Theme.of(context).extension<ShiftTheme>();
  assert(theme != null, 'ShiftTheme no está registrado en ThemeData.extensions');
  return theme ?? ShiftTheme.light(Theme.of(context).colorScheme);
}
