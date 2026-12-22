import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/utils/food_water_estimator.dart';
import 'package:smart_fit_ai/features/nutrition/models/food_product.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_log.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/providers/nutrition_provider.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/food_logger_screen.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/hydration_tracker_card.dart';

void main() {
  group('FoodWaterEstimator', () {
    test('estima agua correctamente por análisis proximal para alimentos en gramos', () {
      final sandia = FoodProduct(
        barcode: 'ins:sandia',
        productName: 'Sandía fresca',
        foodGroup: 'FRUTAS Y DERIVADOS',
        calories: 30,
        proteins100g: 0.6,
        carbs100g: 7.6,
        fats100g: 0.2,
      );
      final waterMl = FoodWaterEstimator.estimateForProduct(sandia, 200);
      expect(waterMl, greaterThan(170));
      expect(waterMl, lessThanOrEqualTo(198));

      final galleta = FoodProduct(
        barcode: 'ins:galleta',
        productName: 'Galleta de soda',
        foodGroup: 'CEREALES Y DERIVADOS',
        calories: 433,
        proteins100g: 10.1,
        carbs100g: 68.0,
        fats100g: 14.7,
      );
      expect(FoodWaterEstimator.estimateForProduct(galleta, 100), 0);

      final aceite = FoodProduct(
        barcode: 'ins:aceite',
        productName: 'Aceite de oliva',
        calories: 884,
        proteins100g: 0,
        carbs100g: 0,
        fats100g: 100,
      );
      expect(FoodWaterEstimator.estimateForProduct(aceite, 15), 0);
    });

    test('respeta water100g explícito y waterMl explícito en MealLog', () {
      final product = FoodProduct(
        barcode: 'fdc:1',
        productName: 'Pepino',
        water100g: 95.2,
      );
      expect(
        FoodWaterEstimator.estimateForProduct(product, 100),
        closeTo(95.2, 0.01),
      );

      final log = MealLog(
        userId: 'u1',
        date: DateTime(2026, 12, 21),
        mealType: MealType.dinner,
        customName: 'Sopa de verduras',
        quantityConsumed: 1,
        unit: 'serving',
        waterMl: 320,
      );
      expect(log.effectiveWaterMl, 320);
    });

    test('estima agua para porciones de sopas, jugos y frutas por nombre', () {
      final sopa = MealLog(
        userId: 'u1',
        date: DateTime(2026, 12, 21),
        mealType: MealType.dinner,
        customName: 'Sopa criolla',
        quantityConsumed: 1,
        unit: 'serving',
      );
      expect(sopa.effectiveWaterMl, 250);

      final jugo = MealLog(
        userId: 'u1',
        date: DateTime(2026, 12, 21),
        mealType: MealType.breakfast,
        customName: 'Jugo de papaya',
        quantityConsumed: 1,
        unit: 'serving',
      );
      expect(jugo.effectiveWaterMl, 220);
    });

    test('sugiere la comida por defecto según la hora del día', () {
      expect(
        FoodWaterEstimator.suggestMealTypeForTime(const TimeOfDay(hour: 8, minute: 0)),
        MealType.breakfast,
      );
      expect(
        FoodWaterEstimator.suggestMealTypeForTime(const TimeOfDay(hour: 13, minute: 30)),
        MealType.lunch,
      );
      expect(
        FoodWaterEstimator.suggestMealTypeForTime(const TimeOfDay(hour: 16, minute: 30)),
        MealType.snack,
      );
      expect(
        FoodWaterEstimator.suggestMealTypeForTime(const TimeOfDay(hour: 20, minute: 15)),
        MealType.dinner,
      );
    });
  });

  group('MealLog serialization', () {
    test('persiste y restaura water_ml, meal_time, date y meal_type', () {
      final original = MealLog(
        id: 'log-1',
        userId: 'user-1',
        date: DateTime(2026, 12, 19),
        mealType: MealType.dinner,
        customName: 'Caldo de gallina',
        quantityConsumed: 1,
        unit: 'serving',
        totalCalories: 350,
        totalProtein: 28,
        totalCarbs: 30,
        totalFat: 10,
        waterMl: 280,
        mealTime: '20:30',
      );

      final json = original.toJson();
      expect(json['water_ml'], 280);
      expect(json['meal_time'], '20:30');
      expect(json['meal_type'], 'dinner');
      expect(json['date'], '2026-12-19');

      final restored = MealLog.fromJson(json);
      expect(restored.waterMl, 280);
      expect(restored.mealTime, '20:30');
      expect(restored.mealType, MealType.dinner);
      expect(restored.date.year, 2026);
      expect(restored.date.month, 12);
      expect(restored.date.day, 19);
    });
  });

  group('HydrationTrackerCard con agua de alimentos', () {
    testWidgets('suma bebidas + agua de alimentos y muestra desglose', (tester) async {
      final logs = [
        MealLog(
          userId: 'u1',
          date: DateTime(2026, 12, 21),
          mealType: MealType.lunch,
          customName: 'Sandía fresca',
          quantityConsumed: 300,
          unit: 'g',
          totalCalories: 90,
          totalProtein: 1.8,
          totalCarbs: 22.8,
          totalFat: 0.6,
          waterMl: 270,
        ),
        MealLog(
          userId: 'u1',
          date: DateTime(2026, 12, 21),
          mealType: MealType.dinner,
          customName: 'Sopa de pollo',
          quantityConsumed: 1,
          unit: 'serving',
          waterMl: 230,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dailyWaterMlProvider.overrideWith((ref) async => 1500),
            dailyLogsProvider.overrideWith((ref) async => logs),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HydrationTrackerCard(
                selectedDate: DateTime(2026, 12, 21),
                targets: const NutritionTargets(
                  calories: 2200,
                  protein: 150,
                  carbs: 220,
                  fat: 70,
                  hydrationLiters: 2.5,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1500 ml bebidas + 500 ml alimentos = 2.00 L total
      expect(find.text('2.00 L'), findsOneWidget);
      expect(find.text('Bebidas: 1.50 L'), findsOneWidget);
      expect(find.text('Alimentos: 0.50 L'), findsOneWidget);
      expect(find.text('Te faltan 0.50 L para tu meta'), findsOneWidget);
    });
  });

  group('FoodDetailSheet con comida, fecha, hora y agua', () {
    testWidgets('muestra aporte de agua y permite cambiar de Snack a Cena', (tester) async {
      final papaya = FoodProduct(
        barcode: 'ins:papaya',
        productName: 'Papaya fresca',
        foodGroup: 'FRUTAS Y DERIVADOS',
        calories: 32,
        proteins100g: 0.4,
        carbs100g: 8.2,
        fats100g: 0.1,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: FoodDetailSheet(
                product: papaya,
                selectedDate: DateTime(2026, 12, 21),
                mealType: MealType.snack,
                initialMealTime: '20:15',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('de agua a tu hidratación diaria'), findsOneWidget);
      expect(find.text('Desayuno'), findsOneWidget);
      expect(find.text('Almuerzo'), findsOneWidget);
      expect(find.text('Cena'), findsOneWidget);
      expect(find.text('Snack'), findsOneWidget);
      expect(find.text('8:15 PM'), findsOneWidget);

      await tester.tap(find.text('Cena'));
      await tester.pumpAndSettle();
      final cenaChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Cena'),
      );
      expect(cenaChip.selected, isTrue);
    });
  });
}
