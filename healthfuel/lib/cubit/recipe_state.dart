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
  final String category;
  final bool favoritesOnly;
  final int count;
  final int? nextOffset;
  final bool isLoadingMore;
  final String? loadMoreError;

  const RecipeLoaded({
    required this.recipes,
    required this.query,
    required this.category,
    required this.favoritesOnly,
    required this.count,
    required this.nextOffset,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  bool get hasMore => nextOffset != null;

  RecipeLoaded copyWith({
    List<Recipe>? recipes,
    int? count,
    int? nextOffset,
    bool clearNextOffset = false,
    bool? isLoadingMore,
    String? loadMoreError,
  }) {
    return RecipeLoaded(
      recipes: recipes ?? this.recipes,
      query: query,
      category: category,
      favoritesOnly: favoritesOnly,
      count: count ?? this.count,
      nextOffset: clearNextOffset ? null : nextOffset ?? this.nextOffset,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: loadMoreError,
    );
  }
}

class RecipeFailure extends RecipeState {
  final String message;

  const RecipeFailure(this.message);
}
