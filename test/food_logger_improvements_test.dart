import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/features/nutrition/models/food_product.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_log.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/food_logger_screen.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/food_visual_badge.dart';

void main() {
  group('resolveFoodVisual', () {
    test('evita falsos positivos por subcadenas y asigna iconos precisos', () {
      expect(resolveFoodVisual('Queso fresco').emoji, '🧀');
      expect(resolveFoodVisual('Maíz morado sin coronta').emoji, '🌽');
      expect(resolveFoodVisual('Leche fresca de vaca').emoji, '🥛');
      expect(resolveFoodVisual('Higo seco').emoji, '🍇');
      expect(resolveFoodVisual('Coliflor cocida').emoji, '🥦');
      expect(resolveFoodVisual('Chocolate bitter').emoji, '🍫');
      expect(resolveFoodVisual('Panela orgánica').emoji, '🍯');
      expect(resolveFoodVisual('Ajo pelado').emoji, '🧄');
      expect(resolveFoodVisual('Pepino con cáscara').emoji, '🥒');
      expect(resolveFoodVisual('Arándano azul').emoji, '🫐');
      expect(resolveFoodVisual('Durazno blanquillo').emoji, '🍑');
      expect(resolveFoodVisual('Galleta de soda').emoji, '🍪');
      expect(resolveFoodVisual('Pulpo cocido').emoji, '🦑');
      expect(resolveFoodVisual('Mantequilla con sal').emoji, '🧈');
      expect(resolveFoodVisual('Quinua cocida').emoji, '🌾');
    });

    test('usa foodGroup como respaldo cuando el nombre es poco común', () {
      expect(
        resolveFoodVisual(
          'Fruta amazónica rara',
          foodGroup: 'FRUTAS Y DERIVADOS',
        ).emoji,
        '🍏',
      );
      expect(
        resolveFoodVisual(
          'Pescado de río local',
          foodGroup: 'PESCADOS Y MARISCOS',
        ).emoji,
        '🐟',
      );
    });
  });

  testWidgets(
    'FoodDetailSheet muestra botones rápidos mejorados con kcal y actualiza porción',
    (tester) async {
      final product = FoodProduct(
        barcode: 'test-chicken',
        productName: 'Pechuga de pollo',
        foodGroup: 'CARNES Y DERIVADOS',
        calories: 165,
        proteins100g: 31,
        carbs100g: 0,
        fats100g: 4,
      );

      double? stagedGrams;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: FoodDetailSheet(
                product: product,
                selectedDate: DateTime(2026, 12, 21),
                mealType: MealType.lunch,
                onStageToPlate: (g, _) => stagedGrams = g,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Porciones rápidas'), findsOneWidget);
      expect(find.text('50 g'), findsOneWidget);
      expect(find.text('150 g'), findsOneWidget);
      expect(find.text('83 kcal'), findsOneWidget);

      await tester.tap(find.text('150 g'));
      await tester.pumpAndSettle();

      expect(find.text('248 kcal'), findsWidgets);

      await tester.tap(find.text('Al plato'));
      await tester.pumpAndSettle();
      expect(stagedGrams, 150);
    },
  );
}
