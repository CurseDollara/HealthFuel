class FoodProduct {
  final String id;
  final String name;
  final String brand;
  final String source;
  final double calories;
  final double protein;
  final double fat;
  final double carbs;
  final List<String> allergens;
  final List<String> traceAllergens;

  const FoodProduct({
    required this.id,
    required this.name,
    this.brand = '',
    this.source = '',
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
    this.allergens = const [],
    this.traceAllergens = const [],
  });

  factory FoodProduct.fromJson(Map<String, dynamic> json) {
    return FoodProduct(
      id: json['_id'] as String? ?? '',
      name: json['name'] as String,
      brand: json['brand'] as String? ?? '',
      source: json['source'] as String? ?? '',
      calories: (json['calories'] as num).toDouble(),
      protein: (json['protein'] as num).toDouble(),
      fat: (json['fat'] as num).toDouble(),
      carbs: (json['carbs'] as num).toDouble(),
      allergens: List<String>.from(json['allergens'] ?? []),
      traceAllergens: List<String>.from(json['trace_allergens'] ?? []),
    );
  }
}
