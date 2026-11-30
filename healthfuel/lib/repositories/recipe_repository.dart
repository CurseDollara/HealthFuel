import '../api/api_client.dart';
import '../models/recipe.dart';

class RecipeRepository {
  final ApiClient apiClient;

  RecipeRepository({
    required this.apiClient,
  });

  Future<List<Recipe>> getRecipes({
    String query = '',
    String goal = '',
    String category = '',
  }) async {
    final queryParameters = <String, String>{};

    if (query.trim().isNotEmpty) {
      queryParameters['query'] = query.trim();
    }

    if (goal.trim().isNotEmpty && goal != 'Все') {
      queryParameters['goal'] = goal;
    }

    if (category.trim().isNotEmpty && category != 'Все') {
      queryParameters['category'] = category;
    }

    final queryString = Uri(queryParameters: queryParameters).query;

    final path = queryString.isEmpty ? '/recipes' : '/recipes?$queryString';

    final response = await apiClient.get(
      path,
      authorized: true,
    );

    final items = response['items'] as List<dynamic>;

    return items
        .map((item) => Recipe.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Recipe> createRecipe({
    required String name,
    required String description,
    required String category,
    required String goal,
    required int prepMinutes,
    required int servings,
    required double calories,
    required double protein,
    required double fat,
    required double carbs,
    required List<String> ingredients,
    required List<String> steps,
  }) async {
    final response = await apiClient.post(
      '/recipes',
      authorized: true,
      body: {
        'name': name,
        'description': description,
        'category': category,
        'goal': goal,
        'prep_minutes': prepMinutes,
        'servings': servings,
        'calories': calories,
        'protein': protein,
        'fat': fat,
        'carbs': carbs,
        'ingredients': ingredients,
        'steps': steps,
      },
    );

    return Recipe.fromJson(response);
  }
}