enum Gender { male, female }

enum Goal { deficit, maintenance, surplus }

enum ActivityLevel {
  sedentary(1.2),
  lightlyActive(1.375),
  active(1.55),
  veryActive(1.725),
  athlete(1.9);

  final double value;
  const ActivityLevel(this.value);
}

class MacroTargets {
  final int calories;
  final int proteinGrams;
  final int fatGrams;
  final int carbGrams;

  MacroTargets({
    required this.calories,
    required this.proteinGrams,
    required this.fatGrams,
    required this.carbGrams,
  });

  @override
  String toString() {
    return 'Calories: $calories, P: ${proteinGrams}g, F: ${fatGrams}g, C: ${carbGrams}g';
  }
}

class MealDistributionSlot {
  const MealDistributionSlot({
    required this.id,
    required this.name,
    required this.percent,
    required this.calories,
    required this.proteinGrams,
    required this.carbGrams,
    required this.fatGrams,
    required this.guidance,
  });

  final String id;
  final String name;
  final int percent;
  final int calories;
  final int proteinGrams;
  final int carbGrams;
  final int fatGrams;
  final String guidance;
}

class NutritionPlanBreakdown {
  const NutritionPlanBreakdown({
    required this.targets,
    required this.bmrKcal,
    required this.tdeeKcal,
    required this.activityLevel,
    required this.activityLabel,
    required this.goal,
    required this.trainingDaysPerWeek,
    required this.creatineGrams,
    required this.hydrationLiters,
    required this.idealDay,
  });

  final MacroTargets targets;
  final int bmrKcal;
  final int tdeeKcal;
  final ActivityLevel activityLevel;
  final String activityLabel;
  final Goal goal;
  final int trainingDaysPerWeek;
  final int creatineGrams;
  final double hydrationLiters;
  final List<MealDistributionSlot> idealDay;
}

class NutritionCalculator {
  static String activityShortLabel(ActivityLevel level) {
    switch (level) {
      case ActivityLevel.sedentary:
        return 'Sedentario';
      case ActivityLevel.lightlyActive:
        return 'Ligero';
      case ActivityLevel.active:
        return 'Moderado';
      case ActivityLevel.veryActive:
        return 'Alto';
      case ActivityLevel.athlete:
        return 'Atleta';
    }
  }

  static ActivityLevel? parseActivityLevel(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in ActivityLevel.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static Goal? parseGoal(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in Goal.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static Gender? parseGender(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in Gender.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static double calculateBMR({
    required double weightKg,
    required double heightCm,
    required int age,
    required Gender gender,
  }) {
    if (!weightKg.isFinite ||
        weightKg <= 0 ||
        !heightCm.isFinite ||
        heightCm <= 0 ||
        age <= 0) {
      throw ArgumentError(
        'Peso, altura y edad deben ser valores positivos y válidos.',
      );
    }
    double bmr = (10 * weightKg) + (6.25 * heightCm) - (5 * age);

    if (gender == Gender.male) {
      bmr += 5;
    } else {
      bmr -= 161;
    }

    return bmr;
  }

  static double calculateTDEE({
    required double bmr,
    required ActivityLevel activityLevel,
  }) {
    return bmr * activityLevel.value;
  }

  static int calculateCreatineGrams(double weightKg) {
    if (!weightKg.isFinite || weightKg <= 0) return 5;
    return (weightKg * 0.1).round().clamp(3, 10);
  }

  static double calculateHydrationLiters({
    required double weightKg,
    int trainingDaysPerWeek = 5,
  }) {
    if (!weightKg.isFinite || weightKg <= 0) return 2.5;
    final days = trainingDaysPerWeek.clamp(0, 7);
    final raw = (weightKg * 0.038) + (days * 0.12);
    return ((raw.clamp(1.8, 6.0)) * 10).round() / 10.0;
  }

  static List<MealDistributionSlot> buildIdealDay({
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
    int creatineGrams = 5,
  }) {
    final safeKcal = calories > 0 ? calories : 2000.0;
    final safeProt = protein >= 0 ? protein : 0.0;
    final safeCarbs = carbs >= 0 ? carbs : 0.0;
    final safeFat = fat >= 0 ? fat : 0.0;

    final specs = [
      (
        'breakfast',
        'Desayuno',
        25,
        'proteínas y carbohidratos',
      ),
      (
        'mid_morning',
        'Media mañana',
        15,
        'algo ligero con proteínas',
      ),
      (
        'lunch',
        'Almuerzo',
        35,
        'proteínas, carbohidratos, grasas buenas y vegetales',
      ),
      (
        'dinner',
        'Cena',
        25,
        'comida proteica o batido post entreno, más ${creatineGrams}g de creatina',
      ),
    ];

    return specs.map((spec) {
      final ratio = spec.$3 / 100.0;
      return MealDistributionSlot(
        id: spec.$1,
        name: spec.$2,
        percent: spec.$3,
        calories: (safeKcal * ratio).round(),
        proteinGrams: (safeProt * ratio).round(),
        carbGrams: (safeCarbs * ratio).round(),
        fatGrams: (safeFat * ratio).round(),
        guidance: spec.$4,
      );
    }).toList();
  }

  static NutritionPlanBreakdown calculateDetailedPlan({
    required double weightKg,
    required double heightCm,
    required int age,
    required Gender gender,
    required ActivityLevel activityLevel,
    required Goal goal,
    int trainingDaysPerWeek = 6,
    double proteinPerKg = 2.0,
    double fatPerKg = 0.8,
  }) {
    final bmr = calculateBMR(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      gender: gender,
    );
    final tdee = calculateTDEE(bmr: bmr, activityLevel: activityLevel);
    final deficitCalories = (tdee * 0.15).round();
    final surplusCalories = (tdee * 0.10).round();

    final targets = calculateTargets(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      gender: gender,
      activityLevel: activityLevel,
      goal: goal,
      proteinPerKg: proteinPerKg,
      fatPerKg: fatPerKg,
      deficitCalories: deficitCalories,
      surplusCalories: surplusCalories,
    );

    final creatine = calculateCreatineGrams(weightKg);
    final hydration = calculateHydrationLiters(
      weightKg: weightKg,
      trainingDaysPerWeek: trainingDaysPerWeek,
    );

    return NutritionPlanBreakdown(
      targets: targets,
      bmrKcal: bmr.round(),
      tdeeKcal: tdee.round(),
      activityLevel: activityLevel,
      activityLabel: activityShortLabel(activityLevel),
      goal: goal,
      trainingDaysPerWeek: trainingDaysPerWeek.clamp(1, 7),
      creatineGrams: creatine,
      hydrationLiters: hydration,
      idealDay: buildIdealDay(
        calories: targets.calories.toDouble(),
        protein: targets.proteinGrams.toDouble(),
        carbs: targets.carbGrams.toDouble(),
        fat: targets.fatGrams.toDouble(),
        creatineGrams: creatine,
      ),
    );
  }

  static MacroTargets calculateTargets({
    required double weightKg,
    required double heightCm,
    required int age,
    required Gender gender,
    required ActivityLevel activityLevel,
    required Goal goal,
    double proteinPerKg = 2.0,
    double fatPerKg = 1.0,
    int deficitCalories = 400,
    int surplusCalories = 300,
  }) {
    if (!proteinPerKg.isFinite ||
        proteinPerKg < 0 ||
        !fatPerKg.isFinite ||
        fatPerKg < 0 ||
        deficitCalories < 0 ||
        surplusCalories < 0) {
      throw ArgumentError(
        'Las preferencias de macros y ajustes calóricos deben ser válidos.',
      );
    }
    final bmr = calculateBMR(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      gender: gender,
    );

    final tdee = calculateTDEE(bmr: bmr, activityLevel: activityLevel);

    double targetCalories = tdee;
    switch (goal) {
      case Goal.deficit:
        targetCalories -= deficitCalories;
        break;
      case Goal.surplus:
        targetCalories += surplusCalories;
        break;
      case Goal.maintenance:
        break;
    }

    if (targetCalories < 1200) targetCalories = 1200;

    double proteinGrams = weightKg * proteinPerKg;
    double proteinCalories = proteinGrams * 4;

    double fatGrams = weightKg * fatPerKg;
    double fatCalories = fatGrams * 9;

    if (proteinCalories + fatCalories > targetCalories) {
      final scale = targetCalories / (proteinCalories + fatCalories);
      proteinGrams *= scale;
      fatGrams *= scale;
      proteinCalories = proteinGrams * 4;
      fatCalories = fatGrams * 9;
    }

    double remainingCalories = targetCalories - proteinCalories - fatCalories;
    if (remainingCalories < 0) remainingCalories = 0;

    double carbGrams = remainingCalories / 4;

    return MacroTargets(
      calories: targetCalories.round(),
      proteinGrams: proteinGrams.round(),
      fatGrams: fatGrams.round(),
      carbGrams: carbGrams.round(),
    );
  }
}
