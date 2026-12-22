import 'digestive_health.dart';

class NutritionTargets {
  final double? weightKg;
  final double? heightCm;
  final int? age;
  final String? gender;
  final String? activityLevel;
  final double? activityFactor;
  final String? goal;
  final int? trainingDaysPerWeek;
  final int? bmrCalories;
  final int? tdeeCalories;
  final int? creatineGrams;
  final double? hydrationLiters;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final DigestiveHealth digestiveHealth;

  const NutritionTargets({
    this.weightKg,
    this.heightCm,
    this.age,
    this.gender,
    this.activityLevel,
    this.activityFactor,
    this.goal,
    this.trainingDaysPerWeek,
    this.bmrCalories,
    this.tdeeCalories,
    this.creatineGrams,
    this.hydrationLiters,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.digestiveHealth = const DigestiveHealth(),
  });

  bool get hasMetabolicBreakdown =>
      bmrCalories != null && tdeeCalories != null && bmrCalories! > 0;

  factory NutritionTargets.fromJson(Map<String, dynamic> json) {
    return NutritionTargets(
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      gender: json['gender']?.toString(),
      activityLevel: json['activity_level']?.toString(),
      activityFactor: (json['activity_factor'] as num?)?.toDouble(),
      goal: json['goal']?.toString(),
      trainingDaysPerWeek: (json['training_days_per_week'] as num?)?.toInt(),
      bmrCalories: (json['bmr_calories'] as num?)?.toInt(),
      tdeeCalories: (json['tdee_calories'] as num?)?.toInt(),
      creatineGrams: (json['creatine_grams'] as num?)?.toInt(),
      hydrationLiters: (json['hydration_liters'] as num?)?.toDouble(),
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      protein: (json['protein'] as num?)?.toDouble() ?? 0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0,
      digestiveHealth: json['digestive_health'] is Map
          ? DigestiveHealth.fromJson(
              Map<String, dynamic>.from(json['digestive_health'] as Map),
            )
          : const DigestiveHealth(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (weightKg != null) 'weight_kg': weightKg,
      if (heightCm != null) 'height_cm': heightCm,
      if (age != null) 'age': age,
      if (gender != null) 'gender': gender,
      if (activityLevel != null) 'activity_level': activityLevel,
      if (activityFactor != null) 'activity_factor': activityFactor,
      if (goal != null) 'goal': goal,
      if (trainingDaysPerWeek != null)
        'training_days_per_week': trainingDaysPerWeek,
      if (bmrCalories != null) 'bmr_calories': bmrCalories,
      if (tdeeCalories != null) 'tdee_calories': tdeeCalories,
      if (creatineGrams != null) 'creatine_grams': creatineGrams,
      if (hydrationLiters != null) 'hydration_liters': hydrationLiters,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'digestive_health': digestiveHealth.toJson(),
    };
  }

  NutritionTargets copyWith({
    double? weightKg,
    double? heightCm,
    int? age,
    String? gender,
    String? activityLevel,
    double? activityFactor,
    String? goal,
    int? trainingDaysPerWeek,
    int? bmrCalories,
    int? tdeeCalories,
    int? creatineGrams,
    double? hydrationLiters,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
    DigestiveHealth? digestiveHealth,
  }) => NutritionTargets(
    weightKg: weightKg ?? this.weightKg,
    heightCm: heightCm ?? this.heightCm,
    age: age ?? this.age,
    gender: gender ?? this.gender,
    activityLevel: activityLevel ?? this.activityLevel,
    activityFactor: activityFactor ?? this.activityFactor,
    goal: goal ?? this.goal,
    trainingDaysPerWeek: trainingDaysPerWeek ?? this.trainingDaysPerWeek,
    bmrCalories: bmrCalories ?? this.bmrCalories,
    tdeeCalories: tdeeCalories ?? this.tdeeCalories,
    creatineGrams: creatineGrams ?? this.creatineGrams,
    hydrationLiters: hydrationLiters ?? this.hydrationLiters,
    calories: calories ?? this.calories,
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    digestiveHealth: digestiveHealth ?? this.digestiveHealth,
  );
}
