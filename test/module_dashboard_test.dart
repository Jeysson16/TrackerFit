import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/health_connect_service.dart';
import 'package:smart_fit_ai/features/home/presentation/widgets/module_header.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/daily_macro_panel.dart';
import 'package:smart_fit_ai/features/training/presentation/widgets/daily_training_hero_panel.dart';

void main() {
  testWidgets(
    'El encabezado alterna módulos por toque y gesto, y abre el perfil',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: DefaultTabController(
            length: 2,
            initialIndex: 1,
            child: Scaffold(
              body: Column(
                children: [
                  ModuleHeader(onProfile: () => opened = true),
                  const Expanded(
                    child: TabBarView(
                      children: [
                        Center(child: Text('Comidas')),
                        Center(child: Text('Sesión')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Tracker'), findsOneWidget);
      expect(find.text('TrackerTreno'), findsNothing);
      await tester.tap(find.text('NutriApp'));
      await tester.pumpAndSettle();
      expect(find.text('Comidas').hitTestable(), findsOneWidget);
      await tester.drag(find.byType(TabBarView), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.text('Sesión').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Perfil'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('El selector de macros usa la meta y el total correctos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DailyMacroPanel(
            totals: {'protein': 35, 'calories': 130},
            targets: NutritionTargets(
              calories: 2000,
              protein: 100,
              carbs: 220,
              fat: 70,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Quedan 1870 kcal'), findsOneWidget);
    await tester.tap(find.text('Proteína'));
    await tester.pumpAndSettle();
    expect(find.text('Quedan 65 g'), findsOneWidget);
  });

  testWidgets(
    'DailyTrainingHeroPanel muestra entrenos, calorías gastadas, pasos y actividad',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyTrainingHeroPanel(
              dayName: 'Lunes',
              weekLabel: 'Semana 1 de 4',
              scheduledRoutines: const [
                ScheduledRoutineSummary(
                  routineId: 'r_cal',
                  routineName: 'Calistenia PPL',
                  sportNames: ['Calistenia'],
                  sessionTitle: 'Lunes: Pull',
                  exerciseCount: 6,
                  isRestDay: false,
                ),
                ScheduledRoutineSummary(
                  routineId: 'r_karate',
                  routineName: 'Kumite Base',
                  sportNames: ['Karate'],
                  sessionTitle: 'Kumite técnico',
                  exerciseCount: 4,
                  isRestDay: false,
                ),
              ],
              trainedSessions: const [
                TrainedSessionEntry(
                  title: 'Lunes: Pull',
                  durationMinutes: 48,
                  completedSets: 18,
                  caloriesBurned: 310,
                ),
              ],
              healthSnapshot: HealthDailySnapshot(
                steps: 6420,
                activeCaloriesKcal: 420,
                distanceMeters: 4850,
                sleepHours: 7.4,
                waterLiters: 1.5,
                avgHeartRateBpm: 72,
                recentWorkouts: const [],
                detectedSources: const ['Google Fit'],
                syncedAt: DateTime(2026, 12, 21, 20, 0),
              ),
              isHealthConnected: true,
            ),
          ),
        ),
      );

      // Default tab: Entreno shows first routine slide (trained)
      expect(find.text('Lunes: Pull'), findsOneWidget);
      expect(find.text('Completado'), findsOneWidget);
      expect(find.text('420 kcal'), findsOneWidget);
      expect(find.text('6.4k'), findsOneWidget);

      // Swipe to second routine slide (Karate)
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Kumite técnico'), findsOneWidget);

      // Switch to Calorías tab
      await tester.tap(find.text('Calorías'));
      await tester.pumpAndSettle();
      expect(find.text('Calorías gastadas del día'), findsOneWidget);

      // Switch to Pasos tab
      await tester.tap(find.text('Pasos'));
      await tester.pumpAndSettle();
      expect(find.text('Pasos del día'), findsOneWidget);

      // Switch to Actividad tab
      await tester.tap(find.text('Actividad'));
      await tester.pumpAndSettle();
      expect(find.text('Actividad y recuperación'), findsOneWidget);
      expect(find.text('7.4 h'), findsOneWidget);
      expect(find.text('72 bpm'), findsOneWidget);
    },
  );
}
