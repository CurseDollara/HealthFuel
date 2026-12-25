import '../api/api_client.dart';
import '../models/diary_entry.dart';
import '../models/food_product.dart';

class DiaryRepository {
  final ApiClient apiClient;

  DiaryRepository({
    required this.apiClient,
  });

  Future<List<FoodProduct>> searchProducts(String query) async {
    final encodedQuery = Uri.encodeQueryComponent(query);

    final response = await apiClient.get(
      '/products/search?query=$encodedQuery',
      authorized: true,
    );

    final items = response['items'] as List<dynamic>;

    return items
        .map((item) => FoodProduct.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<FoodProduct> createProduct({
    required String name,
    required double calories,
    required double protein,
    required double fat,
    required double carbs,
  }) async {
    final response = await apiClient.post(
      '/products',
      authorized: true,
      body: {
        'name': name,
        'calories': calories,
        'protein': protein,
        'fat': fat,
        'carbs': carbs,
      },
    );

    return FoodProduct.fromJson(response);
  }

  Future<DiaryLoadResult> getDiary({
    required String date,
  }) async {
    final response = await apiClient.get(
      '/diary?date=$date',
      authorized: true,
    );

    final entriesJson = response['entries'] as List<dynamic>;
    final totalsJson = response['totals'] as Map<String, dynamic>;

    return DiaryLoadResult(
      date: response['date'] as String,
      entries: entriesJson
          .map((item) => DiaryEntry.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalCalories: (totalsJson['calories'] as num).toDouble(),
      totalProtein: (totalsJson['protein'] as num).toDouble(),
      totalFat: (totalsJson['fat'] as num).toDouble(),
      totalCarbs: (totalsJson['carbs'] as num).toDouble(),
    );
  }

  Future<void> addEntry({
    required String date,
    required FoodProduct product,
    required double amount,
    required String mealType,
    String? recipeId,
  }) async {
    await apiClient.post(
      '/diary/entries',
      authorized: true,
      body: {
        'date': date,
        'meal_type': mealType,
        'product_name': product.name,
        'amount': amount,
        if (recipeId != null) 'recipe_id': recipeId,
        'calories': product.calories,
        'protein': product.protein,
        'fat': product.fat,
        'carbs': product.carbs,
      },
    );
  }

  Future<void> updateEntry({
    required String entryId,
    required String mealType,
    double? amount,
  }) async {
    await apiClient.put(
      '/diary/entries/${Uri.encodeComponent(entryId)}',
      authorized: true,
      body: {'meal_type': mealType, if (amount != null) 'amount': amount},
    );
  }

  Future<DiaryPeriodResult> getSummary({
    required String endDate,
    required int days,
  }) async {
    final response = await apiClient.get(
      '/diary/summary?end=${Uri.encodeQueryComponent(endDate)}&days=$days',
      authorized: true,
    );
    return DiaryPeriodResult.fromJson(response);
  }

  Future<void> deleteEntry(String entryId) async {
    await apiClient.delete(
      '/diary/entries/$entryId',
      authorized: true,
    );
  }
}

class DiaryLoadResult {
  final String date;
  final List<DiaryEntry> entries;

  final double totalCalories;
  final double totalProtein;
  final double totalFat;
  final double totalCarbs;

  const DiaryLoadResult({
    required this.date,
    required this.entries,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalFat,
    required this.totalCarbs,
  });
}

class DiaryDayTotals {
  final String date;
  final int entryCount;
  final Map<String, double> values;

  const DiaryDayTotals({
    required this.date,
    required this.entryCount,
    required this.values,
  });

  factory DiaryDayTotals.fromJson(Map<String, dynamic> json) => DiaryDayTotals(
    date: json['date'] as String,
    entryCount: json['entry_count'] as int,
    values: {
      for (final k in ['calories', 'protein', 'fat', 'carbs'])
        k: (json[k] as num).toDouble(),
    },
  );
}

class DiaryPeriodResult {
  final String start;
  final String end;
  final List<DiaryDayTotals> days;
  final int loggedDays;
  final Map<String, double> totals;
  final Map<String, double?> averages;

  const DiaryPeriodResult({
    required this.start, required this.end, required this.days,
    required this.loggedDays, required this.totals, required this.averages,
  });

  factory DiaryPeriodResult.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'] as Map<String, dynamic>;
    final averages = json['average_logged_day'] as Map<String, dynamic>;
    return DiaryPeriodResult(
      start: json['start'] as String,
      end: json['end'] as String,
      days: (json['days'] as List<dynamic>)
          .map((item) => DiaryDayTotals.fromJson(item as Map<String, dynamic>)).toList(),
      loggedDays: json['logged_days'] as int,
      totals: {for (final k in ['calories', 'protein', 'fat', 'carbs'])
        k: (totals[k] as num).toDouble()},
      averages: {for (final k in ['calories', 'protein', 'fat', 'carbs'])
        k: (averages[k] as num?)?.toDouble()},
    );
  }
}
