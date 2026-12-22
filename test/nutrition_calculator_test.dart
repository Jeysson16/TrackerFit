import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/utils/nutrition_calculator.dart';
import 'package:smart_fit_ai/features/nutrition/models/digestive_health.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_log.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_consultation.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';

void main() {
  MacroTargets calculate({
    Goal goal = Goal.maintenance,
    double protein = 2,
    double fat = 1,
  }) => NutritionCalculator.calculateTargets(
    weightKg: 70,
    heightCm: 170,
    age: 30,
    gender: Gender.male,
    activityLevel: ActivityLevel.lightlyActive,
    goal: goal,
    proteinPerKg: protein,
    fatPerKg: fat,
  );

  test('Calculates known BMR and daily activity expenditure', () {
    expect(
      NutritionCalculator.calculateBMR(
        weightKg: 70,
        heightCm: 170,
        age: 30,
        gender: Gender.male,
      ),
      1617.5,
    );
    expect(
      NutritionCalculator.calculateBMR(
        weightKg: 70,
        heightCm: 170,
        age: 30,
        gender: Gender.female,
      ),
      1451.5,
    );
    final result = calculate();
    expect(result.calories, 2224);
    expect(result.proteinGrams, 140);
    expect(result.fatGrams, 70);
    expect(result.carbGrams, 259);
  });

  test('Adjusts calories for the selected goal', () {
    expect(calculate(goal: Goal.deficit).calories, calculate().calories - 400);
    expect(calculate(goal: Goal.surplus).calories, calculate().calories + 300);
  });

  test(
    'Macro energy stays within rounding tolerance even with high preferences',
    () {
      for (final result in [calculate(), calculate(protein: 8, fat: 8)]) {
        final macroEnergy =
            result.proteinGrams * 4 +
            result.carbGrams * 4 +
            result.fatGrams * 9;
        expect((macroEnergy - result.calories).abs(), lessThanOrEqualTo(9));
        expect(result.carbGrams, greaterThanOrEqualTo(0));
      }
    },
  );

  test('Rejects invalid input rather than persisting unusable totals', () {
    expect(
      () => NutritionCalculator.calculateBMR(
        weightKg: double.nan,
        heightCm: 170,
        age: 30,
        gender: Gender.male,
      ),
      throwsArgumentError,
    );
    expect(() => calculate(protein: -1), throwsArgumentError);
  });

  test(
    'Consultant context includes actual meal names, remaining macros and health',
    () {
      final context = buildNutritionConsultationContext(
        date: DateTime(2026, 11, 5),
        targets: const NutritionTargets(
          calories: 2000,
          protein: 100,
          carbs: 200,
          fat: 70,
          digestiveHealth: DigestiveHealth(
            status: DigestiveHealthStatus.reported,
            condition: 'Gastritis',
          ),
        ),
        meals: [
          MealLog(
            userId: 'user',
            date: DateTime(2026, 11, 5),
            mealType: MealType.lunch,
            foodName: 'Arroz con pollo',
            quantityConsumed: 1,
            unit: 'serving',
            totalCalories: 700,
            totalProtein: 40,
            totalCarbs: 90,
            totalFat: 20,
          ),
        ],
      );
      expect(context['date'], '2026-11-05');
      expect(context['consumed'], {
        'calories': 700.0,
        'protein': 40.0,
        'carbs': 90.0,
        'fat': 20.0,
      });
      expect((context['remaining'] as Map)['calories'], 1300);
      expect((context['digestive_health'] as Map)['condition'], 'Gastritis');
      expect(
        ((context['meals'] as List).single as Map)['name'],
        'Arroz con pollo',
      );
    },
  );
}
