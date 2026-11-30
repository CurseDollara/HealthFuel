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
  }) async {
    await apiClient.post(
      '/diary/entries',
      authorized: true,
      body: {
        'date': date,
        'meal_type': mealType,
        'product_name': product.name,
        'amount': amount,
        'calories': product.calories,
        'protein': product.protein,
        'fat': product.fat,
        'carbs': product.carbs,
      },
    );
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