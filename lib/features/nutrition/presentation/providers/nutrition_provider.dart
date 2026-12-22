import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/riverpod.dart'; // Explicit import

import '../../../../core/services/app_auth_service.dart';
import '../../models/food_product.dart';
import '../../models/meal_log.dart';
import '../../models/nutrition_targets.dart';
import '../../repositories/food_repository.dart';
import '../../repositories/hydration_repository.dart';
import '../../repositories/nutrition_targets_repository.dart';

final selectedDateProvider = StateProvider.autoDispose<DateTime>(
  (ref) => DateTime.now(),
);

final dailyLogsProvider = FutureProvider.autoDispose<List<MealLog>>((
  ref,
) async {
  final repository = ref.watch(foodRepositoryProvider);
  final date = ref.watch(selectedDateProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null || userId.isEmpty) return [];
  return repository.getDailyLogs(date, userId);
});

final allMealLogsProvider = FutureProvider.autoDispose<List<MealLog>>((
  ref,
) async {
  final repository = ref.watch(foodRepositoryProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null || userId.isEmpty) return [];
  return repository.getAllLogs(userId, limit: 2000);
});

final recentDaysLogsProvider = FutureProvider.autoDispose<List<MealLog>>((
  ref,
) async {
  final repository = ref.watch(foodRepositoryProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null || userId.isEmpty) return [];
  final now = DateTime.now();
  final end = DateTime(now.year, now.month, now.day);
  final start = end.subtract(const Duration(days: 29));
  return repository.getLogsBetween(userId, start: start, end: end, limit: 2000);
});

final featuredFoodProductsProvider =
    FutureProvider.autoDispose<List<FoodProduct>>((ref) async {
      final repository = ref.watch(foodRepositoryProvider);
      return repository.getFeaturedProducts();
    });

final nutritionTargetsProvider = FutureProvider.autoDispose<NutritionTargets>((
  ref,
) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null || userId.isEmpty) {
    return const NutritionTargets(calories: 0, protein: 0, carbs: 0, fat: 0);
  }
  final repo = ref.watch(nutritionTargetsRepositoryProvider);
  return repo.getOrCreate(userId);
});

final dailyWaterMlProvider = FutureProvider.autoDispose<int>((ref) async {
  final date = ref.watch(selectedDateProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null || userId.isEmpty) return 0;
  return ref.watch(hydrationRepositoryProvider).getDailyMl(userId, date);
});

final dailyFoodWaterMlProvider = Provider.autoDispose<int>((ref) {
  final logsAsync = ref.watch(dailyLogsProvider);
  return logsAsync.when(
    data: (logs) {
      double total = 0;
      for (final log in logs) {
        total += log.effectiveWaterMl;
      }
      return total.round();
    },
    loading: () => 0,
    error: (_, __) => 0,
  );
});

final dailyHydrationBreakdownProvider =
    Provider.autoDispose<({int drinkMl, int foodMl, int totalMl})>((ref) {
      final drinkMl = ref.watch(dailyWaterMlProvider).valueOrNull ?? 0;
      final foodMl = ref.watch(dailyFoodWaterMlProvider);
      return (drinkMl: drinkMl, foodMl: foodMl, totalMl: drinkMl + foodMl);
    });

final nutritionSummaryProvider = Provider.autoDispose<Map<String, double>>((
  ref,
) {
  final logsAsync = ref.watch(dailyLogsProvider);

  return logsAsync.when(
    data: (logs) {
      double calories = 0;
      double protein = 0;
      double carbs = 0;
      double fat = 0;

      for (var log in logs) {
        calories += log.totalCalories ?? 0;
        protein += log.totalProtein ?? 0;
        carbs += log.totalCarbs ?? 0;
        fat += log.totalFat ?? 0;
      }

      return {
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
      };
    },
    loading: () => {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
    error: (_, __) => {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
  );
});

final dailyMealTypeSummaryProvider =
    Provider.autoDispose<Map<MealType, Map<String, double>>>((ref) {
  final logsAsync = ref.watch(dailyLogsProvider);
  return logsAsync.when(
    data: (logs) {
      final result = <MealType, Map<String, double>>{};
      for (final type in MealType.values) {
        result[type] = {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
      }
      for (final log in logs) {
        final bucket = result[log.mealType]!;
        bucket['calories'] = (bucket['calories'] ?? 0) + (log.totalCalories ?? 0);
        bucket['protein'] = (bucket['protein'] ?? 0) + (log.totalProtein ?? 0);
        bucket['carbs'] = (bucket['carbs'] ?? 0) + (log.totalCarbs ?? 0);
        bucket['fat'] = (bucket['fat'] ?? 0) + (log.totalFat ?? 0);
      }
      return result;
    },
    loading: () => {},
    error: (_, __) => {},
  );
});
