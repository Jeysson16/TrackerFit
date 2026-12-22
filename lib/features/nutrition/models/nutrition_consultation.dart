import 'dart:math' as math;

import 'meal_log.dart';
import 'nutrition_targets.dart';

class NutritionMessage {
  final String id;
  final String role;
  final String text;
  final DateTime createdAt;

  const NutritionMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
  });

  factory NutritionMessage.fromJson(Map<String, dynamic> json) =>
      NutritionMessage(
        id: json['id'] as String,
        role: json['role'] as String,
        text: json['text'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role,
    'text': text,
    'created_at': createdAt.toIso8601String(),
  };
}

Map<String, dynamic> buildNutritionConsultationContext({
  required DateTime date,
  required NutritionTargets targets,
  required List<MealLog> meals,
  Map<String, dynamic>? trainingPlan,
  List<Map<String, dynamic>> recentWorkouts = const [],
}) {
  final totals = <String, double>{
    'calories': 0,
    'protein': 0,
    'carbs': 0,
    'fat': 0,
  };
  for (final meal in meals) {
    totals['calories'] = totals['calories']! + (meal.totalCalories ?? 0);
    totals['protein'] = totals['protein']! + (meal.totalProtein ?? 0);
    totals['carbs'] = totals['carbs']! + (meal.totalCarbs ?? 0);
    totals['fat'] = totals['fat']! + (meal.totalFat ?? 0);
  }
  final goals = {
    'calories': targets.calories,
    'protein': targets.protein,
    'carbs': targets.carbs,
    'fat': targets.fat,
  };
  return {
    'date': date.toIso8601String().split('T').first,
    'daily_targets': goals,
    'consumed': totals,
    'remaining': {
      for (final key in goals.keys)
        key: math.max(0, goals[key]! - totals[key]!),
    },
    'digestive_health': targets.digestiveHealth.toJson(),
    'meals': meals
        .map(
          (meal) => {
            'name':
                meal.customName ??
                meal.foodName ??
                meal.foodProductBarcode ??
                'Comida registrada',
            'meal_type': meal.mealType.name,
            'quantity': meal.quantityConsumed,
            'unit': meal.unit,
            'calories': meal.totalCalories,
            'protein': meal.totalProtein,
            'carbs': meal.totalCarbs,
            'fat': meal.totalFat,
          },
        )
        .toList(),
    'active_training_plan': trainingPlan,
    'recent_workouts': recentWorkouts,
  };
}
