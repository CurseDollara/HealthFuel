import '../models/recipe.dart';

abstract class RecipeState {
  const RecipeState();
}

class RecipeInitial extends RecipeState {
  const RecipeInitial();
}

class RecipeLoading extends RecipeState {
  const RecipeLoading();
}

class RecipeLoaded extends RecipeState {
  final List<Recipe> recipes;
  final String query;
  final String goal;
  final String category;

  const RecipeLoaded({
    required this.recipes,
    required this.query,
    required this.goal,
    required this.category,
  });
}

class RecipeFailure extends RecipeState {
  final String message;

  const RecipeFailure(this.message);
}