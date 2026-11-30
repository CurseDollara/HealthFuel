import 'package:flutter_bloc/flutter_bloc.dart';

import '../repositories/recipe_repository.dart';
import 'recipe_state.dart';

class RecipeCubit extends Cubit<RecipeState> {
  final RecipeRepository recipeRepository;

  RecipeCubit({
    required this.recipeRepository,
  }) : super(const RecipeInitial());

  String _query = '';
  String _goal = 'Все';
  String _category = 'Все';

  Future<void> loadRecipes({
    String? query,
    String? goal,
    String? category,
  }) async {
    emit(const RecipeLoading());

    try {
      _query = query ?? _query;
      _goal = goal ?? _goal;
      _category = category ?? _category;

      final recipes = await recipeRepository.getRecipes(
        query: _query,
        goal: _goal,
        category: _category,
      );

      emit(
        RecipeLoaded(
          recipes: recipes,
          query: _query,
          goal: _goal,
          category: _category,
        ),
      );
    } catch (error) {
      emit(RecipeFailure(error.toString()));
    }
  }

  Future<void> search(String query) {
    return loadRecipes(query: query);
  }

  Future<void> changeGoal(String goal) {
    return loadRecipes(goal: goal);
  }

  Future<void> changeCategory(String category) {
    return loadRecipes(category: category);
  }

  Future<bool> createRecipe({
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
    try {
      await recipeRepository.createRecipe(
        name: name,
        description: description,
        category: category,
        goal: goal,
        prepMinutes: prepMinutes,
        servings: servings,
        calories: calories,
        protein: protein,
        fat: fat,
        carbs: carbs,
        ingredients: ingredients,
        steps: steps,
      );

      await loadRecipes();

      return true;
    } catch (error) {
      emit(RecipeFailure(error.toString()));

      return false;
    }
  }
}