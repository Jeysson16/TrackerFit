class FoodProduct {
  final String barcode;
  final String productName;
  final String? brand;
  final String? servingSize;
  final double? calories;
  final double? proteins100g;
  final double? carbs100g;
  final double? fats100g;
  final double? water100g;
  final String? imageUrl;
  final String? foodGroup;
  final String? sourceUrl;

  FoodProduct({
    required this.barcode,
    required this.productName,
    this.brand,
    this.servingSize,
    this.calories,
    this.proteins100g,
    this.carbs100g,
    this.fats100g,
    this.water100g,
    this.imageUrl,
    this.foodGroup,
    this.sourceUrl,
  });

  factory FoodProduct.fromJson(Map<String, dynamic> json) {
    return FoodProduct(
      barcode: json['barcode'] as String,
      productName: json['product_name'] as String,
      brand: json['brand'] as String?,
      servingSize: json['serving_size'] as String?,
      calories: (json['calories'] as num?)?.toDouble(),
      proteins100g: (json['proteins_100g'] as num?)?.toDouble(),
      carbs100g: (json['carbs_100g'] as num?)?.toDouble(),
      fats100g: (json['fats_100g'] as num?)?.toDouble(),
      water100g: (json['water_100g'] as num?)?.toDouble(),
      imageUrl: json['image_url'] as String?,
      foodGroup: json['food_group'] as String?,
      sourceUrl: json['source_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'barcode': barcode,
      'product_name': productName,
      'brand': brand,
      'serving_size': servingSize,
      'calories': calories,
      'proteins_100g': proteins100g,
      'carbs_100g': carbs100g,
      'fats_100g': fats100g,
      if (water100g != null) 'water_100g': water100g,
      'image_url': imageUrl,
      'food_group': foodGroup,
      'source_url': sourceUrl,
    };
  }
}
