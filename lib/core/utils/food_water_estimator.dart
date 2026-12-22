import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/nutrition/models/food_product.dart';
import '../../features/nutrition/models/meal_log.dart';

/// Utilidades para estimar el contenido de agua de alimentos y sugerir
/// la comida por defecto según la hora del día.
class FoodWaterEstimator {
  const FoodWaterEstimator._();

  /// Sugiere el tipo de comida por defecto según la hora local.
  static MealType suggestMealTypeForTime(TimeOfDay time) {
    final minutes = time.hour * 60 + time.minute;
    if (minutes >= 5 * 60 && minutes < 11 * 60) {
      return MealType.breakfast;
    }
    if (minutes >= 11 * 60 && minutes < 16 * 60) {
      return MealType.lunch;
    }
    if (minutes >= 18 * 60 + 30 || minutes < 2 * 60) {
      return MealType.dinner;
    }
    return MealType.snack;
  }

  /// Estima los ml de agua aportados por [grams] gramos de un [FoodProduct].
  static double estimateForProduct(FoodProduct product, double grams) {
    if (!grams.isFinite || grams <= 0) return 0;

    if (product.water100g != null &&
        product.water100g!.isFinite &&
        product.water100g! >= 0) {
      return (product.water100g!.clamp(0.0, 100.0) * grams / 100.0);
    }

    return estimateFromMacrosAndName(
      name: product.productName,
      foodGroup: product.foodGroup,
      quantity: grams,
      unit: 'g',
      protein: product.proteins100g != null
          ? product.proteins100g! * grams / 100.0
          : null,
      carbs: product.carbs100g != null
          ? product.carbs100g! * grams / 100.0
          : null,
      fat: product.fats100g != null
          ? product.fats100g! * grams / 100.0
          : null,
    );
  }

  /// Estima los ml de agua para un [MealLog]. Si el registro ya trae [waterMl]
  /// explícito, se respeta ese valor.
  static double estimateForMealLog(MealLog log) {
    if (log.waterMl != null && log.waterMl!.isFinite && log.waterMl! >= 0) {
      return log.waterMl!;
    }

    final name = log.customName ?? log.foodName ?? '';
    return estimateFromMacrosAndName(
      name: name,
      quantity: log.quantityConsumed,
      unit: log.unit,
      protein: log.totalProtein,
      carbs: log.totalCarbs,
      fat: log.totalFat,
    );
  }

  /// Estima el agua (ml) a partir del nombre, unidad y macros totales.
  ///
  /// Para alimentos en `g` con macros conocidos aplica análisis proximal:
  /// `100g ≈ agua + proteína + carbohidratos + grasa + cenizas (~2%)`.
  /// Para bebidas o porciones (`serving`, `cup`, etc.) usa tablas de
  /// referencia por palabras clave.
  static double estimateFromMacrosAndName({
    required String name,
    String? foodGroup,
    required double quantity,
    required String unit,
    double? protein,
    double? carbs,
    double? fat,
  }) {
    if (!quantity.isFinite || quantity <= 0) return 0;

    final normName = _normalize(name);
    final normGroup = _normalize(foodGroup ?? '');
    final normUnit = unit.trim().toLowerCase();

    // 1. Bebidas o líquidos en ml: ~85-99% agua.
    if (normUnit == 'ml') {
      final ratio = _liquidWaterRatio(normName);
      return (quantity * ratio).clamp(0.0, quantity);
    }

    // 2. Alimentos en gramos.
    if (normUnit == 'g') {
      // Si es explícitamente seco o grasa pura, limitar agua.
      if (_isPureFatOrOil(normName)) return 0;

      final hasMacros = protein != null || carbs != null || fat != null;
      if (hasMacros) {
        final p = math.max(0.0, protein ?? 0.0);
        final c = math.max(0.0, carbs ?? 0.0);
        final f = math.max(0.0, fat ?? 0.0);
        final solids = p + c + f;
        // Cenizas/minerales ~2% de la masa total.
        final proximateWater = math.max(0.0, quantity - solids - quantity * 0.02);
        // Si el residuo es muy pequeño (<8%), considerar aporte despreciable en secos.
        if (proximateWater / quantity < 0.08) {
          return 0;
        }
        return proximateWater.clamp(0.0, quantity * 0.99);
      }

      final ratio = _foodWaterRatioByName(normName, normGroup);
      return (quantity * ratio).clamp(0.0, quantity);
    }

    // 3. Tazas / vasos (cup / cups ≈ 240 ml).
    if (normUnit == 'cup' || normUnit == 'cups' || normUnit == 'taza' || normUnit == 'tazas') {
      final ratio = _foodWaterRatioByName(normName, normGroup, defaultRatio: 0.78);
      return (quantity * 240.0 * ratio).clamp(0.0, quantity * 240.0);
    }

    // 4. Porciones (serving / unit): usar estimación por palabras clave.
    final mlPerServing = _servingWaterMlByName(normName, normGroup);
    if (mlPerServing > 0) {
      return mlPerServing * quantity;
    }

    return 0;
  }

  static bool _isPureFatOrOil(String normName) {
    return _matchesAny(normName, const [
      'aceite',
      'manteca',
      'mantequilla',
      'margarina',
      'azucar',
      'miel',
    ]);
  }

  static double _liquidWaterRatio(String normName) {
    if (_matchesAny(normName, const ['agua', 'te ', 'infusion', 'mate', 'manzanilla', 'anis'])) {
      return 0.99;
    }
    if (_matchesAny(normName, const ['cafe', 'americano', 'chicha', 'limonada', 'emoliente'])) {
      return 0.95;
    }
    if (_matchesAny(normName, const ['leche', 'jugo', 'zumo', 'extracto', 'caldo', 'sopa', 'yogur', 'yogurt', 'batido', 'licuado', 'smoothie'])) {
      return 0.87;
    }
    return 0.88;
  }

  static double _foodWaterRatioByName(
    String normName,
    String normGroup, {
    double defaultRatio = 0.0,
  }) {
    if (_matchesAny(normName, const ['pepino', 'lechuga', 'apio', 'espinaca', 'calabacin', 'zapallo', 'tomate', 'rabano', 'sandia', 'melon', 'fresa', 'caldo', 'sopa', 'aguadito', 'menestron', 'chupe', 'infusion', 'te ', 'cafe', 'chicha', 'jugo', 'limonada', 'emoliente'])) {
      return 0.90;
    }
    if (_matchesAny(normName, const ['papaya', 'naranja', 'mandarina', 'pina', 'manzana', 'pera', 'durazno', 'melocoton', 'ciruela', 'kiwi', 'mango', 'uva', 'arandano', 'leche', 'yogur', 'yogurt', 'batido', 'licuado', 'brocoli', 'coliflor', 'zanahoria', 'cebolla', 'pimiento', 'ensalada', 'avena cocida'])) {
      return 0.85;
    }
    if (_matchesAny(normName, const ['platano', 'banana', 'palta', 'papa', 'camote', 'yuca', 'arroz cocido', 'quinua cocida', 'huevo', 'pollo', 'pescado', 'atun', 'carne'])) {
      return 0.70;
    }
    if (normGroup.contains('fruta') || normGroup.contains('verdura')) {
      return 0.85;
    }
    if (normGroup.contains('leche') || normGroup.contains('bebida')) {
      return 0.87;
    }
    return defaultRatio;
  }

  static double _servingWaterMlByName(String normName, String normGroup) {
    if (_matchesAny(normName, const ['sopa', 'caldo', 'aguadito', 'menestron', 'chupe', 'crema de'])) {
      return 250;
    }
    if (_matchesAny(normName, const ['jugo', 'zumo', 'extracto', 'batido', 'licuado', 'smoothie', 'chicha', 'limonada', 'emoliente', 'infusion', 'manzanilla', 'te ', 'cafe', 'leche', 'agua'])) {
      return 220;
    }
    if (_matchesAny(normName, const ['yogur', 'yogurt', 'avena'])) {
      return 160;
    }
    if (_matchesAny(normName, const ['sandia', 'melon', 'papaya', 'ensalada'])) {
      return 150;
    }
    if (_matchesAny(normName, const ['naranja', 'manzana', 'pera', 'mandarina', 'pina', 'fresa', 'durazno', 'mango', 'uva', 'pepino', 'tomate', 'fruta'])) {
      return 110;
    }
    if (normGroup.contains('fruta') || normGroup.contains('verdura')) {
      return 100;
    }
    return 0;
  }

  static bool _matchesAny(String text, List<String> keywords) {
    final padded = ' $text ';
    for (final k in keywords) {
      if (padded.contains(k)) return true;
    }
    return false;
  }

  static String _normalize(String text) {
    var value = text.toLowerCase();
    const accents = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    for (final entry in accents.entries) {
      value = value.replaceAll(entry.key, entry.value);
    }
    return value.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }
}
