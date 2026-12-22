class MealScanEstimate {
  final String mealName;
  final String basisUnit;
  final double basisQuantity;
  final Map<String, double> macros;
  final double? waterMlPerBasis;

  const MealScanEstimate({
    required this.mealName,
    required this.basisUnit,
    required this.basisQuantity,
    required this.macros,
    this.waterMlPerBasis,
  });

  factory MealScanEstimate.fromJson(Map<String, dynamic> json) {
    final basis =
        json['nutrition_basis'] as Map? ?? json['serving'] as Map? ?? {};
    final rawMacros =
        json['macros_per_basis'] as Map? ?? json['macros'] as Map? ?? {};
    final quantity = (basis['quantity'] as num?)?.toDouble() ?? 1;
    final unit = (basis['unit'] ?? 'serving').toString();
    if (!quantity.isFinite ||
        quantity <= 0 ||
        !['g', 'ml', 'serving'].contains(unit)) {
      throw const FormatException(
        'No se pudo identificar la porción. Prueba con otra foto.',
      );
    }
    final macros = <String, double>{};
    for (final key in ['calories', 'protein', 'carbs', 'fat']) {
      final value = (rawMacros[key] as num?)?.toDouble();
      if (value == null || !value.isFinite || value < 0) {
        throw const FormatException(
          'Faltan datos de nutrientes. Prueba con otra foto.',
        );
      }
      macros[key] = value;
    }
    final rawWater =
        (rawMacros['water_ml'] as num?)?.toDouble() ??
        (json['water_ml'] as num?)?.toDouble();
    final validWater =
        rawWater != null && rawWater.isFinite && rawWater >= 0 ? rawWater : null;
    return MealScanEstimate(
      mealName: (json['meal_name'] ?? 'Mi comida').toString(),
      basisUnit: unit,
      basisQuantity: quantity,
      macros: macros,
      waterMlPerBasis: validWater,
    );
  }

  Map<String, double> forQuantity(double quantity) {
    if (!quantity.isFinite || quantity <= 0) {
      throw const FormatException('Indica una cantidad mayor que cero.');
    }
    return {
      for (final entry in macros.entries)
        entry.key: entry.value * quantity / basisQuantity,
      if (waterMlPerBasis != null)
        'water_ml': waterMlPerBasis! * quantity / basisQuantity,
    };
  }

  String get unitLabel => switch (basisUnit) {
    'g' => 'gramos',
    'ml' => 'mililitros',
    _ => 'porciones',
  };
}
