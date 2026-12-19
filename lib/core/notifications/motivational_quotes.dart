import 'dart:math';

/// Catálogo de frases motivacionales para los días de trabajo sin hitos.
const List<String> motivationalQuotes = <String>[
  'Un día a la vez, lo importante es avanzar.',
  'El esfuerzo de hoy también construye tus días de descanso.',
  'Detrás de cada turno hay una familia esperando.',
  'La constancia hace la diferencia. ¡Vamos con todo!',
];

/// Selecciona frases al azar en ejecución real y de forma determinista en
/// pruebas, donde se inyecta `Random(seed)`.
class MotivationalQuotePicker {
  MotivationalQuotePicker({Random? random}) : _random = random ?? Random();

  final Random _random;

  String next() =>
      motivationalQuotes[_random.nextInt(motivationalQuotes.length)];
}
