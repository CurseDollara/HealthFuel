import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/recipe_cubit.dart';
import '../cubit/recipe_state.dart';
import '../models/recipe.dart';
import 'create_recipe_screen.dart';
import 'recipe_detail_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final _searchController = TextEditingController();

  static const List<String> goals = [
    'Все',
    'Похудение',
    'Поддержание веса',
    'Набор массы',
  ];

  static const List<String> categories = [
    'Все',
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  void initState() {
    super.initState();

    context.read<RecipeCubit>().loadRecipes();
  }

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RecipeCubit, RecipeState>(
      listener: (context, state) {
        if (state is RecipeFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
            ),
          );
        }
      },
      builder: (context, state) {
        if (state is RecipeInitial || state is RecipeLoading) {
          return const Scaffold(
            appBar: _RecipesAppBar(),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (state is RecipeFailure) {
          return Scaffold(
            appBar: const _RecipesAppBar(),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 12),
                    _RetryButton(),
                  ],
                ),
              ),
            ),
          );
        }

        final loadedState = state as RecipeLoaded;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Рецепты'),
            actions: [
              IconButton(
                tooltip: 'Обновить',
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  context.read<RecipeCubit>().loadRecipes();
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CreateRecipeScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Создать рецепт'),
          ),
          body: RefreshIndicator(
            onRefresh: () {
              return context.read<RecipeCubit>().loadRecipes();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSearchBlock(loadedState),
                const SizedBox(height: 16),
                if (loadedState.recipes.isEmpty)
                  _buildEmptyState(context)
                else
                  ...loadedState.recipes.map(_buildRecipeCard),
                const SizedBox(height: 90),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBlock(RecipeLoaded state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextFormField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Поиск рецепта',
                hintText: 'Например: овсяноблин, курица, салат',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _search,
                ),
              ),
              onFieldSubmitted: (_) {
                _search();
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: state.goal,
              decoration: const InputDecoration(
                labelText: 'Цель',
                border: OutlineInputBorder(),
              ),
              items: goals.map((goal) {
                return DropdownMenuItem(
                  value: goal,
                  child: Text(goal),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }

                context.read<RecipeCubit>().changeGoal(value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: state.category,
              decoration: const InputDecoration(
                labelText: 'Категория',
                border: OutlineInputBorder(),
              ),
              items: categories.map((category) {
                return DropdownMenuItem(
                  value: category,
                  child: Text(category),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }

                context.read<RecipeCubit>().changeCategory(value);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.clear),
              label: const Text('Сбросить фильтры'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecipeCard(Recipe recipe) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.menu_book),
        title: Text(recipe.name),
        subtitle: Text(
          '${recipe.category} • ${recipe.goal}\n'
              '${recipe.calories.round()} ккал • '
              '${recipe.protein.toStringAsFixed(1)} Б / '
              '${recipe.fat.toStringAsFixed(1)} Ж / '
              '${recipe.carbs.toStringAsFixed(1)} У',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RecipeDetailScreen(
                recipe: recipe,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.search_off,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'Рецепты не найдены',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Попробуйте очистить поиск, выбрать другие фильтры или создать собственный рецепт.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _search() {
    context.read<RecipeCubit>().search(
      _searchController.text.trim(),
    );
  }

  void _clearFilters() {
    _searchController.clear();

    context.read<RecipeCubit>().loadRecipes(
      query: '',
      goal: 'Все',
      category: 'Все',
    );
  }
}

class _RecipesAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _RecipesAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Рецепты'),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _RetryButton extends StatelessWidget {
  const _RetryButton();

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: () {
        context.read<RecipeCubit>().loadRecipes();
      },
      child: const Text('Повторить'),
    );
  }
}