import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/recipe.dart';
import '../repositories/recipe_repository.dart';
import 'recipe_state.dart';

class RecipeCubit extends Cubit<RecipeState> {
  final RecipeRepository recipeRepository;
  static const int pageSize = 20;

  RecipeCubit({
    required this.recipeRepository,
  }) : super(const RecipeInitial());

  String _query = '';
  String _category = 'Все';
  bool _favoritesOnly = false;

  // An older request must not overwrite a newer search or filter.
  int _requestGeneration = 0;

  Future<void> loadRecipes({
    String? query,
    String? category,
    bool? favoritesOnly,
  }) async {
    if (isClosed) return;
    _query = query ?? _query;
    _category = category ?? _category;
    _favoritesOnly = favoritesOnly ?? _favoritesOnly;
    final generation = ++_requestGeneration;
    final requestedQuery = _query;
    final requestedCategory = _category;
    final requestedFavorites = _favoritesOnly;
    emit(const RecipeLoading());

    try {
      final page = await recipeRepository.getRecipes(
        query: requestedQuery,
        category: requestedCategory,
        favoritesOnly: requestedFavorites,
        limit: pageSize,
      );

      if (isClosed || generation != _requestGeneration) return;
      emit(RecipeLoaded(
        recipes: page.items,
        query: requestedQuery,
        category: requestedCategory,
        favoritesOnly: requestedFavorites,
        count: page.count,
        nextOffset: page.nextOffset,
      ));
    } catch (error) {
      if (isClosed || generation != _requestGeneration) return;
      emit(RecipeFailure(error.toString()));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (isClosed || current is! RecipeLoaded ||
        current.isLoadingMore || !current.hasMore) {
      return;
    }

    final generation = _requestGeneration;
    emit(current.copyWith(isLoadingMore: true));

    try {
      final page = await recipeRepository.getRecipes(
        query: current.query,
        category: current.category,
        favoritesOnly: current.favoritesOnly,
        limit: pageSize,
        offset: current.nextOffset!,
      );

      if (isClosed || generation != _requestGeneration) return;

      // Preserve the server order and avoid duplicate cards.
      final byId = <String, Recipe>{
        for (final recipe in current.recipes) recipe.id: recipe,
        for (final recipe in page.items) recipe.id: recipe,
      };

      emit(current.copyWith(
        recipes: byId.values.toList(),
        count: page.count,
        nextOffset: page.nextOffset,
        clearNextOffset: page.nextOffset == null,
        isLoadingMore: false,
      ));
    } catch (error) {
      if (isClosed || generation != _requestGeneration) return;
      emit(current.copyWith(
        isLoadingMore: false,
        loadMoreError: error.toString(),
      ));
    }
  }

  Future<void> search(String query) => loadRecipes(query: query);
  Future<void> changeCategory(String category) =>
      loadRecipes(category: category);

  Future<void> setFavorite(String id, bool favorite) async {
    await recipeRepository.setFavorite(id, favorite);
    if (!isClosed) await loadRecipes();
  }

  Future<bool> createRecipe({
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
    try {
      await recipeRepository.createRecipe(
        name: name,
        description: description,
        category: category,
        prepMinutes: prepMinutes,
        servings: servings,
        calories: calories,
        protein: protein,
        fat: fat,
        carbs: carbs,
        ingredients: ingredients,
        steps: steps,
      );
    } catch (_) {
      // The form already shows an error. Keep the catalogue unchanged.
      return false;
    }

    await loadRecipes();
    return true;
  }
}
