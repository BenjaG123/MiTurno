import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/app/app_dependencies.dart';
import 'package:miturno/app/miturno_app.dart';

import 'features/support/in_memory_repositories.dart';

void main() {
  testWidgets('smoke test: sin patrón muestra el configurador', (
    tester,
  ) async {
    final patternRepository = InMemoryShiftPatternRepository();
    final overrideRepository = InMemoryShiftOverrideRepository();

    await tester.pumpWidget(
      MiturnoApp(
        dependencies: AppDependencies(
          patternRepository: patternRepository,
          overrideRepository: overrideRepository,
        ),
        initialMonth: DateTime.utc(2026, 12, 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pattern-configurator')), findsOneWidget);
    expect(find.text('Configura tu jornada'), findsOneWidget);
    expect(find.byKey(const Key('calendar-screen')), findsNothing);
  });
}
