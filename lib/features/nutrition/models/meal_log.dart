import 'package:flutter/material.dart';

import '../../../core/utils/food_water_estimator.dart';

enum MealType { breakfast, lunch, dinner, snack }

class MealLog {
  final String? id;
  final String userId;
  final DateTime date;
  final MealType mealType;
  final String? foodProductBarcode;
  final String? foodName;
  final String? customName;
  final double quantityConsumed;
  final String unit;
  final double? totalCalories;
  final double? totalProtein;
  final double? totalCarbs;
  final double? totalFat;
  final double? waterMl;
  final String? mealTime;

  MealLog({
    this.id,
    required this.userId,
    required this.date,
    required this.mealType,
    this.foodProductBarcode,
    this.foodName,
    this.customName,
    required this.quantityConsumed,
    required this.unit,
    this.totalCalories,
    this.totalProtein,
    this.totalCarbs,
    this.totalFat,
    this.waterMl,
    this.mealTime,
  });

  static String formatTimeOfDay(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static TimeOfDay? parseTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  static String formatDisplayTime(String? raw) {
    final parsed = parseTime(raw);
    if (parsed == null) return '';
    final period = parsed.hour >= 12 ? 'PM' : 'AM';
    final hour12 = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final minute = parsed.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  static String formatUnit(String unit, {double quantity = 1}) {
    final normalized = unit.trim().toLowerCase();
    if (normalized == 'serving' ||
        normalized == 'servings' ||
        normalized == 'porcion' ||
        normalized == 'porción' ||
        normalized == 'porciones') {
      return (quantity - 1).abs() < 0.01 ? 'porción' : 'porciones';
    }
    if (normalized == 'unit' || normalized == 'units') {
      return (quantity - 1).abs() < 0.01 ? 'unidad' : 'unidades';
    }
    if (normalized == 'cup' || normalized == 'cups') {
      return (quantity - 1).abs() < 0.01 ? 'taza' : 'tazas';
    }
    if (normalized == 'tbsp') return 'cda';
    if (normalized == 'tsp') return 'cdta';
    return unit;
  }

  String get formattedQuantity {
    final qtyText = quantityConsumed % 1 == 0
        ? quantityConsumed.round().toString()
        : quantityConsumed.toStringAsFixed(1);
    return '$qtyText ${formatUnit(unit, quantity: quantityConsumed)}';
  }

  String? get formattedTime {
    final text = formatDisplayTime(mealTime);
    return text.isEmpty ? null : text;
  }

  /// Agua aportada por este alimento en ml (usa [waterMl] si fue registrado
  /// explícitamente, o estima a partir de macros/cantidad/nombre).
  double get effectiveWaterMl => FoodWaterEstimator.estimateForMealLog(this);

  MealLog copyWith({
    String? id,
    String? userId,
    DateTime? date,
    MealType? mealType,
    String? foodProductBarcode,
    String? foodName,
    String? customName,
    double? quantityConsumed,
    String? unit,
    double? totalCalories,
    double? totalProtein,
    double? totalCarbs,
    double? totalFat,
    double? waterMl,
    bool clearWaterMl = false,
    String? mealTime,
    bool clearMealTime = false,
  }) {
    return MealLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      mealType: mealType ?? this.mealType,
      foodProductBarcode: foodProductBarcode ?? this.foodProductBarcode,
      foodName: foodName ?? this.foodName,
      customName: customName ?? this.customName,
      quantityConsumed: quantityConsumed ?? this.quantityConsumed,
      unit: unit ?? this.unit,
      totalCalories: totalCalories ?? this.totalCalories,
      totalProtein: totalProtein ?? this.totalProtein,
      totalCarbs: totalCarbs ?? this.totalCarbs,
      totalFat: totalFat ?? this.totalFat,
      waterMl: clearWaterMl ? null : (waterMl ?? this.waterMl),
      mealTime: clearMealTime ? null : (mealTime ?? this.mealTime),
    );
  }

  factory MealLog.fromJson(Map<String, dynamic> json) {
    return MealLog(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      date: DateTime.parse(json['date'] as String),
      mealType: MealType.values.firstWhere(
        (e) => e.name == json['meal_type'],
        orElse: () => MealType.snack,
      ),
      foodProductBarcode: json['food_product_barcode'] as String?,
      foodName: json['food_name'] as String?,
      customName: json['custom_name'] as String?,
      quantityConsumed: (json['quantity_consumed'] as num).toDouble(),
      unit: json['unit'] as String,
      totalCalories: (json['total_calories'] as num?)?.toDouble(),
      totalProtein: (json['total_protein'] as num?)?.toDouble(),
      totalCarbs: (json['total_carbs'] as num?)?.toDouble(),
      totalFat: (json['total_fat'] as num?)?.toDouble(),
      waterMl: (json['water_ml'] as num?)?.toDouble(),
      mealTime: json['meal_time'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'date': date.toIso8601String().split('T')[0],
      'meal_type': mealType.name,
      'food_product_barcode': foodProductBarcode,
      'food_name': foodName,
      'custom_name': customName,
      'quantity_consumed': quantityConsumed,
      'unit': unit,
      'total_calories': totalCalories,
      'total_protein': totalProtein,
      'total_carbs': totalCarbs,
      'total_fat': totalFat,
      if (waterMl != null) 'water_ml': waterMl,
      'meal_time': mealTime,
    };
  }
}
