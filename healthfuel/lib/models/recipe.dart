class Recipe {
  final String id;
  final String recipeId;
  final String name;
  final String description;
  final String category;
  final int prepMinutes;
  final int servings;

  final double calories;
  final double protein;
  final double fat;
  final double carbs;

  final List<String> ingredients;
  final List<String> steps;

  final String sourceName;
  final String sourceUrl;
  final String sourceLicense;
  final bool isFavorite;
  final bool nutritionEstimated;
  final int? assumedServingWeight;
  final bool nutritionInconsistent;
  final List<String> possibleAllergens;

  const Recipe({
    required this.id,
    required this.recipeId,
    required this.name,
    required this.description,
    required this.category,
    required this.prepMinutes,
    required this.servings,
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.ingredients,
    required this.steps,
    required this.sourceName,
    required this.sourceUrl,
    required this.sourceLicense,
    this.isFavorite = false,
    this.nutritionEstimated = false,
    this.assumedServingWeight,
    this.nutritionInconsistent = false,
    this.possibleAllergens = const [],
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: json['_id'] as String,
      recipeId: json['recipe_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? '',
      prepMinutes: json['prep_minutes'] as int? ?? 0,
      servings: json['servings'] as int? ?? 1,
      calories: (json['calories'] as num).toDouble(),
      protein: (json['protein'] as num).toDouble(),
      fat: (json['fat'] as num).toDouble(),
      carbs: (json['carbs'] as num).toDouble(),
      ingredients: List<String>.from(json['ingredients'] ?? []),
      steps: List<String>.from(json['steps'] ?? []),
      sourceName: json['source_name'] as String? ?? '',
      sourceUrl: json['source_url'] as String? ?? '',
      sourceLicense: json['source_license'] as String? ?? '',
      isFavorite: json['is_favorite'] == true,
      nutritionEstimated: json['nutrition_estimated'] == true,
      assumedServingWeight: (json['assumed_serving_weight_g'] as num?)?.toInt(),
      nutritionInconsistent: json['nutrition_inconsistent'] == true,
      possibleAllergens: List<String>.from(json['possible_allergens'] ?? []),
    );
  }
}
