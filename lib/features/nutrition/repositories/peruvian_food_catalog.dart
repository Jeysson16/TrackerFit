import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/food_product.dart';

enum FoodCategory {
  all('Todos', ''),
  fruit('Frutas', 'frutas'),
  tuber('Tubérculos', 'tuberculos'),
  grain('Cereales', 'cereales'),
  vegetable('Verduras', 'verduras'),
  legume('Menestras', 'leguminosas'),
  protein('Proteínas', 'carnes');

  final String label;
  final String group;
  const FoodCategory(this.label, this.group);

  bool includes(FoodProduct food) {
    if (this == all) return true;
    final value = normalizeFoodSearch(food.foodGroup ?? '');
    if (this == protein) {
      return ['carnes', 'pescados', 'huevos', 'leches'].any(value.startsWith);
    }
    return value.startsWith(group);
  }
}

String normalizeFoodSearch(String text) {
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
  const aliases = {
    'banana': 'platano',
    'banano': 'platano',
    'aguacate': 'palta',
    'quinoa': 'quinua',
    'frejol': 'frijol',
    'frejoles': 'frijol',
    'frijoles': 'frijol',
    'jengibre': 'kion',
    'batata': 'camote',
    'boniato': 'camote',
    'chicharos': 'arveja',
    'lentejas': 'lenteja',
  };
  return value
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .map((word) => aliases[word] ?? word)
      .join(' ');
}

class PeruvianFoodCatalog {
  static List<FoodProduct>? _foods;

  Future<List<FoodProduct>> getAll() async => _foods ??= await _load();

  Future<List<FoodProduct>> _load() async {
    final json =
        jsonDecode(
              await rootBundle.loadString('assets/data/peruvian_foods.json'),
            )
            as Map<String, dynamic>;
    return (json['foods'] as List)
        .map(
          (item) =>
              FoodProduct.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<List<FoodProduct>> search(String query) async {
    final terms = normalizeFoodSearch(
      query,
    ).split(' ').where((term) => term.isNotEmpty).toList();
    final all = await getAll();
    final matches = all.where((food) {
      final name = normalizeFoodSearch(food.productName);
      final words = name.split(' ');
      return terms.every((term) => words.any((word) => word.startsWith(term)));
    }).toList();
    matches.sort((a, b) {
      final popular = _rank(a).compareTo(_rank(b));
      return popular != 0 ? popular : a.productName.compareTo(b.productName);
    });
    return matches;
  }

  int _rank(FoodProduct food) {
    const common = [
      'ins:C59',
      'ins:C71',
      'ins:C42',
      'ins:C40',
      'ins:C41',
      'ins:C55',
      'ins:C69',
      'ins:A53',
      'ins:A2',
      'ins:U18',
      'ins:U3',
      'ins:T53',
      'ins:F26',
    ];
    final index = common.indexOf(food.barcode);
    return index < 0 ? common.length : index;
  }
}
