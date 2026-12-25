class DiaryEntry {
  final String id;
  final String date;
  final String productName;
  final double amount;
  final String mealType;
  final String unit;
  final bool nutritionEstimated;
  final bool nutritionInconsistent;

  final double calories;
  final double protein;
  final double fat;
  final double carbs;

  final double totalCalories;
  final double totalProtein;
  final double totalFat;
  final double totalCarbs;

  const DiaryEntry({
    required this.id,
    required this.date,
    required this.productName,
    required this.amount,
    required this.mealType,
    this.unit = "g",
    this.nutritionEstimated = false,
    this.nutritionInconsistent = false,
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalFat,
    required this.totalCarbs,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    return DiaryEntry(
      id: json['_id'] as String,
      date: json['date'] as String,
      productName: json['product_name'] as String,
      amount: (json['amount'] as num).toDouble(),
      mealType: json['meal_type'] as String,
      unit: json['unit'] as String? ?? 'g',
      nutritionEstimated: json['nutrition_estimated'] == true,
      nutritionInconsistent: json['nutrition_inconsistent'] == true,
      calories: (json['calories'] as num).toDouble(),
      protein: (json['protein'] as num).toDouble(),
      fat: (json['fat'] as num).toDouble(),
      carbs: (json['carbs'] as num).toDouble(),
      totalCalories: (json['total_calories'] as num).toDouble(),
      totalProtein: (json['total_protein'] as num).toDouble(),
      totalFat: (json['total_fat'] as num).toDouble(),
      totalCarbs: (json['total_carbs'] as num).toDouble(),
    );
  }
}
