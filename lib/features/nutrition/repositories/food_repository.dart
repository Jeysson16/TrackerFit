import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/services/app_config.dart';
import '../../../core/services/health_connect_service.dart';
import '../models/food_product.dart';
import '../models/meal_log.dart';
import 'peruvian_food_catalog.dart';

final foodRepositoryProvider = Provider(
  (ref) => FoodRepository(FirebaseFirestore.instance),
);

class FoodRepository {
  static const _offHeaders = {
    'User-Agent': 'TrackerFit/1.0 (nutrition search)',
    'Accept': 'application/json',
  };
  static const _demoFoodBarcodes = {
    '100000000001',
    '100000000002',
    '100000000003',
    '100000000004',
    '100000000005',
    '100000000006',
  };
  final FirebaseFirestore _firestore;
  final PeruvianFoodCatalog _peruvianCatalog = PeruvianFoodCatalog();

  FoodRepository(this._firestore);

  Future<FoodProduct?> getFoodByBarcode(String barcode) async {
    try {
      final docName = barcode;
      final docSnap = await _firestore
          .collection('food_products')
          .doc(docName)
          .get();

      if (docSnap.exists) {
        return FoodProduct.fromJson(docSnap.data()!);
      }
    } catch (e) {
      debugPrint('Firebase cache miss error: $e');
    }

    return await _fetchFromOpenFoodFacts(barcode);
  }

  Future<FoodProduct?> _fetchFromOpenFoodFacts(String barcode) async {
    final url = Uri.parse(
      'https://world.openfoodfacts.net/api/v0/product/$barcode.json',
    );
    try {
      final response = await http.get(url, headers: _offHeaders);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 1) {
          final product = data['product'];
          final foodProduct = FoodProduct(
            barcode: barcode,
            productName: product['product_name'] ?? 'Producto sin nombre',
            brand: product['brands'],
            servingSize: product['serving_size'],
            calories: _parseNutrient(product['nutriments'], 'energy-kcal_100g'),
            proteins100g: _parseNutrient(
              product['nutriments'],
              'proteins_100g',
            ),
            carbs100g: _parseNutrient(
              product['nutriments'],
              'carbohydrates_100g',
            ),
            fats100g: _parseNutrient(product['nutriments'], 'fat_100g'),
            imageUrl: product['image_front_url'],
          );

          await _cacheProduct(foodProduct);
          return foodProduct;
        }
      }
    } catch (e) {
      debugPrint('OFF Error: $e');
    }
    return null;
  }

  double? _parseNutrient(Map<String, dynamic>? nutriments, String key) {
    if (nutriments == null) return null;
    final val = nutriments[key];
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val);
    return null;
  }

  Future<void> _cacheProduct(FoodProduct product) async {
    try {
      await _firestore
          .collection('food_products')
          .doc(product.barcode)
          .set(product.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Cache error: $e');
    }
  }

  Future<List<FoodProduct>> searchFood(String query) async {
    final normalizedQuery = query.trim();
    final local = await _peruvianCatalog.search(normalizedQuery);
    if (local.isNotEmpty || normalizedQuery.isEmpty) return local;

    final sources = await Future.wait([
      _searchFoodDataCentral(normalizedQuery),
      _searchOpenFoodFacts(normalizedQuery),
      _searchFirebase(
        normalizedQuery,
      ).timeout(const Duration(seconds: 5), onTimeout: () => []),
    ]);

    final productsByBarcode = <String, FoodProduct>{};
    for (final product in sources.expand((products) => products)) {
      productsByBarcode[product.barcode] = product;
    }

    return productsByBarcode.values.toList();
  }

  Future<List<FoodProduct>> _searchFoodDataCentral(String query) async {
    final uri = Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search', {
      'api_key': AppConfig.foodDataCentralApiKey,
      'query': query,
      'pageSize': '20',
      'dataType': 'SR Legacy',
    });

    try {
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        debugPrint('FoodData Central search status: ${response.statusCode}');
        return [];
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['foods'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(_foodProductFromFoodDataCentral)
          .whereType<FoodProduct>()
          .toList();
    } catch (e) {
      debugPrint('FoodData Central search error: $e');
      return [];
    }
  }

  FoodProduct? _foodProductFromFoodDataCentral(Map<String, dynamic> food) {
    final fdcId = food['fdcId']?.toString();
    final name = food['description']?.toString().trim();
    if (fdcId == null || name == null || name.isEmpty) return null;

    final nutrients = (food['foodNutrients'] as List? ?? [])
        .whereType<Map<String, dynamic>>();
    double? nutrientValue({required int id, required String namePart}) {
      for (final nutrient in nutrients) {
        final nutrientId = nutrient['nutrientId'];
        final nutrientName = nutrient['nutrientName']?.toString().toLowerCase();
        if (nutrientId == id || nutrientName?.contains(namePart) == true) {
          return (nutrient['value'] as num?)?.toDouble();
        }
      }
      return null;
    }

    final servingSize = food['servingSize']?.toString();
    final servingUnit = food['servingSizeUnit']?.toString();
    return FoodProduct(
      barcode: 'fdc:$fdcId',
      productName: name,
      brand: 'USDA FoodData Central',
      servingSize: servingSize == null
          ? null
          : '$servingSize${servingUnit == null ? '' : ' $servingUnit'}',
      calories: nutrientValue(id: 1008, namePart: 'energy'),
      proteins100g: nutrientValue(id: 1003, namePart: 'protein'),
      carbs100g: nutrientValue(id: 1005, namePart: 'carbohydrate'),
      fats100g: nutrientValue(id: 1004, namePart: 'total lipid'),
      water100g: nutrientValue(id: 1051, namePart: 'water'),
    );
  }

  Future<List<FoodProduct>> _searchFirebase(String query) async {
    try {
      final response = await _firestore
          .collection('food_products')
          .where('product_name', isGreaterThanOrEqualTo: query)
          .where('product_name', isLessThanOrEqualTo: '$query\uf8ff')
          .limit(10)
          .get();

      return response.docs
          .map((e) => FoodProduct.fromJson(e.data()))
          .where((product) => !_demoFoodBarcodes.contains(product.barcode))
          .toList();
    } catch (e) {
      debugPrint('Firebase food search error: $e');
      return [];
    }
  }

  Future<List<FoodProduct>> _searchOpenFoodFacts(String query) async {
    final uri = Uri.https('world.openfoodfacts.net', '/cgi/search.pl', {
      'search_terms': query,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '20',
      'fields':
          'code,product_name,brands,serving_size,nutriments,image_front_url',
    });

    try {
      final response = await http
          .get(uri, headers: _offHeaders)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final products = (data['products'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(_foodProductFromOpenFoodFactsSearch)
          .whereType<FoodProduct>()
          .toList();

      for (final product in products.take(10)) {
        _cacheProduct(product).ignore();
      }

      return products;
    } catch (e) {
      debugPrint('OFF search error: $e');
      return [];
    }
  }

  FoodProduct? _foodProductFromOpenFoodFactsSearch(
    Map<String, dynamic> product,
  ) {
    final barcode = product['code']?.toString();
    final name = product['product_name']?.toString().trim();
    if (barcode == null || barcode.isEmpty || name == null || name.isEmpty) {
      return null;
    }

    final nutriments = (product['nutriments'] is Map)
        ? Map<String, dynamic>.from(product['nutriments'] as Map)
        : <String, dynamic>{};

    return FoodProduct(
      barcode: barcode,
      productName: name,
      brand: product['brands']?.toString(),
      servingSize: product['serving_size']?.toString(),
      calories: _parseNutrient(nutriments, 'energy-kcal_100g'),
      proteins100g: _parseNutrient(nutriments, 'proteins_100g'),
      carbs100g: _parseNutrient(nutriments, 'carbohydrates_100g'),
      fats100g: _parseNutrient(nutriments, 'fat_100g'),
      imageUrl: product['image_front_url']?.toString(),
    );
  }

  Future<List<FoodProduct>> getFeaturedProducts({int limit = 6}) async {
    final foods = await _peruvianCatalog.search('');
    return foods.take(limit).toList();
  }

  Future<void> logMeal(MealLog log) async {
    if (!log.quantityConsumed.isFinite ||
        log.quantityConsumed <= 0 ||
        [
          log.totalCalories,
          log.totalProtein,
          log.totalCarbs,
          log.totalFat,
        ].any((value) => value != null && (!value.isFinite || value < 0))) {
      throw ArgumentError(
        'La cantidad debe ser positiva y los nutrientes no pueden ser negativos.',
      );
    }
    final doc = (log.id != null && log.id!.isNotEmpty)
        ? _firestore.collection('meal_logs').doc(log.id)
        : _firestore.collection('meal_logs').doc();

    await doc.set({...log.toJson(), 'id': doc.id}, SetOptions(merge: true));

    // Sincronización opcional en segundo plano hacia Health Connect / Google Fit.
    HealthConnectService()
        .saveMeal(
          date: log.date,
          mealTypeName: log.mealType.name,
          name:
              log.customName ??
              log.foodName ??
              log.foodProductBarcode ??
              'Comida TrackerFit',
          calories: log.totalCalories,
          protein: log.totalProtein,
          carbs: log.totalCarbs,
          fat: log.totalFat,
        )
        .ignore();
  }

  Future<List<MealLog>> getDailyLogs(DateTime date, String userId) async {
    final dateStr = date.toIso8601String().split('T')[0];
    final response = await _firestore
        .collection('meal_logs')
        .where('user_id', isEqualTo: userId)
        .where('date', isEqualTo: dateStr)
        .get();

    return response.docs.map((e) => MealLog.fromJson(e.data())).toList();
  }

  Future<List<MealLog>> getAllLogs(String userId, {int limit = 500}) async {
    try {
      final response = await _firestore
          .collection('meal_logs')
          .where('user_id', isEqualTo: userId)
          .orderBy('date', descending: true)
          .limit(limit)
          .get();
      return response.docs.map((e) => MealLog.fromJson(e.data())).toList();
    } catch (_) {
      final response = await _firestore
          .collection('meal_logs')
          .where('user_id', isEqualTo: userId)
          .get();

      final logs = response.docs
          .map((e) => MealLog.fromJson(e.data()))
          .toList();
      logs.sort((a, b) => b.date.compareTo(a.date));
      return logs.take(limit).toList();
    }
  }

  Future<List<MealLog>> getLogsBetween(
    String userId, {
    required DateTime start,
    required DateTime end,
    int limit = 2000,
  }) async {
    final startStr = start.toIso8601String().split('T')[0];
    final endStr = end.toIso8601String().split('T')[0];
    try {
      final response = await _firestore
          .collection('meal_logs')
          .where('user_id', isEqualTo: userId)
          .where('date', isGreaterThanOrEqualTo: startStr)
          .where('date', isLessThanOrEqualTo: endStr)
          .orderBy('date', descending: true)
          .limit(limit)
          .get();
      return response.docs.map((e) => MealLog.fromJson(e.data())).toList();
    } catch (_) {
      final response = await _firestore
          .collection('meal_logs')
          .where('user_id', isEqualTo: userId)
          .get();

      final logs = response.docs.map((e) => MealLog.fromJson(e.data())).where((
        log,
      ) {
        final dateStr = log.date.toIso8601String().split('T')[0];
        return dateStr.compareTo(startStr) >= 0 &&
            dateStr.compareTo(endStr) <= 0;
      }).toList();
      logs.sort((a, b) => b.date.compareTo(a.date));
      return logs.take(limit).toList();
    }
  }

  Future<void> deleteMealLog(String id) async {
    if (id.isEmpty) return;
    await _firestore.collection('meal_logs').doc(id).delete();
  }
}
