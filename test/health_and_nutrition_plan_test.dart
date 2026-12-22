import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/health_connect_service.dart';
import 'package:smart_fit_ai/core/utils/nutrition_calculator.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/hydration_tracker_card.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/nutrition_plan_breakdown_card.dart';
import 'package:smart_fit_ai/features/profile/presentation/screens/health_sync_screen.dart';

void main() {
  test(
    'calculateDetailedPlan computes BMR, TDEE, creatine, hydration and ideal day',
    () {
      final plan = NutritionCalculator.calculateDetailedPlan(
        weightKg: 81,
        heightCm: 175,
        age: 29,
        gender: Gender.male,
        activityLevel: ActivityLevel.veryActive,
        goal: Goal.deficit,
        trainingDaysPerWeek: 6,
      );

      // Mifflin-St Jeor: 10*81 + 6.25*175 - 5*29 + 5 = 810 + 1093.75 - 145 + 5 = 1763.75
      expect(plan.bmrKcal, 1764);
      expect(plan.tdeeKcal, (1763.75 * 1.725).round());
      expect(plan.activityLabel, 'Alto');
      expect(plan.creatineGrams, 8);
      expect(plan.hydrationLiters, closeTo(3.8, 0.1));
      expect(plan.targets.proteinGrams, 162);
      expect(plan.targets.fatGrams, 65);
      expect(plan.idealDay.length, 4);
      expect(
        plan.idealDay.fold<int>(0, (sum, slot) => sum + slot.percent),
        100,
      );
      expect(plan.idealDay.last.guidance, contains('8g de creatina'));
    },
  );

  test('NutritionTargets serializes metabolic breakdown fields cleanly', () {
    const targets = NutritionTargets(
      weightKg: 81,
      heightCm: 175,
      age: 29,
      gender: 'male',
      activityLevel: 'veryActive',
      activityFactor: 1.725,
      goal: 'deficit',
      trainingDaysPerWeek: 6,
      bmrCalories: 1760,
      tdeeCalories: 3036,
      creatineGrams: 8,
      hydrationLiters: 3.8,
      calories: 2580,
      protein: 162,
      carbs: 337,
      fat: 65,
    );

    final roundTrip = NutritionTargets.fromJson(targets.toJson());
    expect(roundTrip.hasMetabolicBreakdown, isTrue);
    expect(roundTrip.bmrCalories, 1760);
    expect(roundTrip.tdeeCalories, 3036);
    expect(roundTrip.creatineGrams, 8);
    expect(roundTrip.hydrationLiters, 3.8);
    expect(roundTrip.trainingDaysPerWeek, 6);
  });

  testWidgets(
    'NutritionPlanBreakdownCard displays BMR, TDEE, creatine, hydration and ideal day',
    (tester) async {
      const targets = NutritionTargets(
        weightKg: 81,
        heightCm: 175,
        age: 29,
        gender: 'male',
        activityLevel: 'veryActive',
        activityFactor: 1.725,
        goal: 'deficit',
        trainingDaysPerWeek: 6,
        bmrCalories: 1760,
        tdeeCalories: 3036,
        creatineGrams: 8,
        hydrationLiters: 3.8,
        calories: 2580,
        protein: 162,
        carbs: 337,
        fat: 65,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionPlanBreakdownCard(
                targets: targets,
                onRecalculate: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('2,580 kcal / día'), findsOneWidget);
      expect(find.text('1,760 kcal'), findsOneWidget);
      expect(find.text('3,036 kcal'), findsOneWidget);
      expect(find.text('8g CREATINA'), findsOneWidget);
      expect(find.text('3.8L HIDRATACIÓN'), findsOneWidget);
      expect(find.text('Tu día ideal'), findsOneWidget);
      expect(find.text('Desayuno · 25%'), findsOneWidget);
      expect(find.text('Almuerzo · 35%'), findsOneWidget);
    },
  );

  test('HealthConnectService maps friendly source names', () {
    expect(
      HealthConnectService.friendlySourceName('com.google.android.apps.fitness'),
      'Google Fit',
    );
    expect(
      HealthConnectService.friendlySourceName('com.topstep.fitcloudpro'),
      'FitCloudPro',
    );
    expect(
      HealthConnectService.friendlySourceName('com.smartfitai.smart_fit_ai'),
      'TrackerFit',
    );
  });

  testWidgets('HealthSyncScreen renders status hero and FitCloudPro guide', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          healthSyncStatusProvider.overrideWith(
            (ref) async => const HealthSyncStatus(
              isAvailable: true,
              isConnected: true,
              statusLabel: 'Conectado (lectura y escritura)',
            ),
          ),
          healthHistoryProvider.overrideWith((ref, days) async => const []),
          healthDailySnapshotProvider.overrideWith(
            (ref) async => HealthDailySnapshot(
              steps: 7840,
              activeCaloriesKcal: 420,
              distanceMeters: 5600,
              avgHeartRateBpm: 74,
              lastHeartRateBpm: 71,
              sleepHours: 7.4,
              latestWeightKg: 81.0,
              waterLiters: 2.25,
              recentWorkouts: const [],
              detectedSources: const ['Google Fit', 'FitCloudPro'],
              syncedAt: DateTime(2026, 12, 20, 22, 30),
            ),
          ),
        ],
        child: const MaterialApp(home: HealthSyncScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Google Fit'), findsOneWidget);
    expect(find.text('7840'), findsOneWidget);
    expect(find.text('420 kcal'), findsOneWidget);
    expect(find.byTooltip('Actualizar permisos'), findsOneWidget);
    expect(find.byTooltip('Ajustes'), findsOneWidget);
    expect(find.byTooltip('Sincronizar ahora'), findsOneWidget);
    expect(find.text('FitCloudPro'), findsNothing);
  });

  testWidgets('HydrationTrackerCard adds and subtracts daily water intake', (
    tester,
  ) async {
    const targets = NutritionTargets(
      calories: 2580,
      protein: 162,
      carbs: 337,
      fat: 65,
      hydrationLiters: 3.8,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [currentUserIdProvider.overrideWithValue('test_user_water')],
        child: MaterialApp(
          home: Scaffold(
            body: HydrationTrackerCard(
              selectedDate: DateTime(2026, 12, 21),
              targets: targets,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agua del día'), findsOneWidget);
    expect(find.text('0.00 L'), findsOneWidget);
    expect(find.text('/ 3.8 L'), findsOneWidget);

    await tester.tap(find.text('+500 ml'));
    await tester.pumpAndSettle();

    expect(find.text('0.50 L'), findsOneWidget);
    expect(find.text('-250 ml'), findsOneWidget);

    await tester.tap(find.text('-250 ml'));
    await tester.pumpAndSettle();

    expect(find.text('0.25 L'), findsOneWidget);
  });
}
