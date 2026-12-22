import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/bootstrap_status.dart';
import 'package:smart_fit_ai/features/home/presentation/screens/welcome_onboarding_screen.dart';

void main() {
  testWidgets(
    'Muestra logo y bienvenida limpia, actualiza estado y entra al home al finalizar',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = ValueNotifier<AppBootstrapState>(
        const AppBootstrapState.initial(),
      );
      addTearDown(state.dispose);

      var completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: WelcomeOnboardingScreen(
            bootstrapListenable: state,
            minimumDisplayDuration: const Duration(milliseconds: 500),
            onCompleted: () => completed = true,
            homeBuilder: (_) => const Scaffold(
              body: Center(child: Text('Pantalla Principal Lista')),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bienvenido'), findsOneWidget);
      expect(tester.getCenter(find.text('Bienvenido')).dx, closeTo(180.0, 1.0));
      expect(
        tester.getCenter(find.text('Preparando tu espacio...')).dx,
        closeTo(180.0, 1.0),
      );
      expect(find.text('Tracker · NutriApp'), findsOneWidget);
      expect(find.text('Preparando tu espacio...'), findsOneWidget);
      expect(find.text('Continuar ahora'), findsNothing);

      state.value = const AppBootstrapState(
        stage: AppBootstrapStage.syncingData,
        progress: 0.78,
        message: 'Sincronizando rutinas y progreso...',
        localReady: true,
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Sincronizando rutinas y progreso...'), findsOneWidget);
      expect(find.text('Continuar ahora'), findsNothing);

      state.value = const AppBootstrapState(
        stage: AppBootstrapStage.ready,
        progress: 1.0,
        message: '¡Todo listo!',
        localReady: true,
        isReady: true,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 450));

      expect(completed, isTrue);
      expect(find.text('Pantalla Principal Lista'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
