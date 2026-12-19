import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/motivational_quotes.dart';

void main() {
  test('el catálogo contiene las cuatro frases exactas', () {
    expect(motivationalQuotes, <String>[
      'Un día a la vez, lo importante es avanzar.',
      'El esfuerzo de hoy también construye tus días de descanso.',
      'Detrás de cada turno hay una familia esperando.',
      'La constancia hace la diferencia. ¡Vamos con todo!',
    ]);
  });

  test('misma semilla produce la misma secuencia', () {
    final first = MotivationalQuotePicker(random: Random(7));
    final second = MotivationalQuotePicker(random: Random(7));

    final expected = List<String>.generate(12, (_) => first.next());
    final actual = List<String>.generate(12, (_) => second.next());

    expect(actual, expected);
    expect(expected.every(motivationalQuotes.contains), isTrue);
  });

  test('sin semilla las frases siguen perteneciendo al catálogo', () {
    final picker = MotivationalQuotePicker();
    expect(
      List<String>.generate(20, (_) => picker.next())
          .every(motivationalQuotes.contains),
      isTrue,
    );
  });
}
