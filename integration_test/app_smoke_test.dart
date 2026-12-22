import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:smart_fit_ai/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('smoke: tabs + key flows', (tester) async {
    Future<void> settle([int seconds = 3]) async {
      final totalTicks = seconds * 5;
      for (var i = 0; i < totalTicks; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await app.main();
    await settle(8);
    final verticalScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable &&
          (widget.axisDirection == AxisDirection.down ||
              widget.axisDirection == AxisDirection.up),
    );

    final navBar = find.byType(TabBar);
    expect(navBar, findsOneWidget);

    expect(
      find.descendant(of: navBar, matching: find.text('NutriApp')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('TrackerTreno')),
      findsOneWidget,
    );
    expect(find.byTooltip('Perfil'), findsOneWidget);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('TrackerTreno')),
    );
    await settle(5);
    expect(find.text('Entrenamiento'), findsOneWidget);

    await tester.tap(find.text('Plan IA'));
    await settle(4);
    expect(find.text('Planificador IA'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle();

    await tester.tap(find.text('Estadísticas'));
    await settle(4);
    expect(find.widgetWithText(AppBar, 'Estadísticas'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Marcas y progreso'),
      250,
      scrollable: verticalScrollable,
    );
    await settle();
    expect(find.text('Marcas y progreso'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Gimnasio').first);
    await settle();
    await tester.scrollUntilVisible(
      find.text('Plan Híbrido: VBT + Karate'),
      250,
      scrollable: verticalScrollable,
    );
    await tester.tap(find.text('Plan Híbrido: VBT + Karate'));
    await settle(5);

    expect(find.text('Comenzar Rutina'), findsOneWidget);
    await tester.tap(find.text('Comenzar Rutina'));
    await settle(5);

    expect(find.text('Agregar serie'), findsOneWidget);
    expect(find.text('Finalizar'), findsOneWidget);
    await tester.tap(find.text('Finalizar'));
    await tester.pump(const Duration(seconds: 4));

    final completedTitle = find.text('Entrenamiento completado');
    if (completedTitle.evaluate().isNotEmpty) {
      expect(completedTitle, findsOneWidget);
      expect(find.text('Resumen de la sesión'), findsOneWidget);
      expect(find.text('Ajuste del ciclo'), findsOneWidget);
      expect(find.text('Volver al inicio'), findsOneWidget);
      await tester.tap(find.text('Volver al inicio'));
      await settle(5);
    } else {
      await tester.binding.handlePopRoute();
      await settle();
      await tester.binding.handlePopRoute();
      await settle();
    }

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('TrackerTreno')),
    );
    await settle(4);
    expect(find.text('Programa activo'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Editar plantillas'),
      300,
      scrollable: verticalScrollable,
    );
    await tester.tap(find.text('Editar plantillas'));
    await settle(4);
    expect(find.text('Plantillas de Rutina'), findsOneWidget);
    await tester.tap(find.text('Editor'));
    await settle(4);
    expect(find.text('Editor de rutinas'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle();
    await tester.binding.handlePopRoute();
    await settle();

    expect(find.text('Historial y estadísticas'), findsOneWidget);
    await tester.ensureVisible(find.text('Historial y estadísticas'));
    await tester.tap(find.text('Historial y estadísticas'));
    await settle(4);
    expect(find.widgetWithText(AppBar, 'Estadísticas'), findsOneWidget);
    expect(find.text('Rendimiento reciente'), findsOneWidget);
    expect(find.text('30D'), findsOneWidget);
    final microcycleComparison = find.text('Comparativa por microciclo');
    if (microcycleComparison.evaluate().isNotEmpty) {
      await tester.ensureVisible(microcycleComparison);
      expect(microcycleComparison, findsOneWidget);
    }
    expect(find.text('Carga reciente'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle();

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('NutriApp')),
    );
    await settle();
    expect(find.text('Registrar comida'), findsOneWidget);
    await tester.tap(find.text('Registrar comida'));
    await settle(5);
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Registrar comida'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle();

    await tester.tap(find.byTooltip('Perfil'));
    await settle();
    expect(find.widgetWithText(AppBar, 'Perfil'), findsOneWidget);
  });
}
