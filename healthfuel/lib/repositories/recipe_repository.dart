import '../api/api_client.dart';
import '../models/recipe.dart';

class RecipePage {
  final List<Recipe> items;
  final int count;
  final int? nextOffset;

  const RecipePage({
    required this.items,
    required this.count,
    required this.nextOffset,
  });
}

class RecipeRepository {
  final ApiClient apiClient;

  RecipeRepository({
    required this.apiClient,
  });

  Future<RecipePage> getRecipes({
    String query = '',
    String category = '',
    bool favoritesOnly = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final queryParameters = <String, String>{
      'limit': limit.toString(),
      'favorites_only': favoritesOnly.toString(),
      'offset': offset.toString(),
    };

    if (query.trim().isNotEmpty) {
      queryParameters['query'] = query.trim();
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

    return RecipePage(
      items: items
          .map((item) => Recipe.fromJson(item as Map<String, dynamic>))
          .toList(),
      count: response['count'] as int,
      nextOffset: response['next_offset'] as int?,
    );
  }

  Future<Recipe> getRecipeById(String id) async {
    final response = await apiClient.get(
      '/recipes/${Uri.encodeComponent(id)}',
      authorized: true,
    );
    return Recipe.fromJson(response);
  }

  Future<void> setFavorite(String id, bool favorite) async {
    final path = '/recipes/favorites/${Uri.encodeComponent(id)}';
    if (favorite) {
      await apiClient.put(path, authorized: true, body: {});
    } else {
      await apiClient.delete(path, authorized: true);
    }
  }

  Future<Recipe> createRecipe({
    required String name,
    required String description,
    required String category,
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
