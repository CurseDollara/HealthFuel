import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../models/food_product.dart';
import '../models/recipe.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;

  const RecipeDetailScreen({
    super.key,
    required this.recipe,
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  bool _isSaving = false;

  static const List<String> mealTypes = [
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;

    return Scaffold(
      appBar: AppBar(
        title: Text(recipe.name),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildMainCard(context, recipe),
          const SizedBox(height: 12),
          _buildNutritionCard(context, recipe),
          const SizedBox(height: 12),
          _buildIngredientsCard(context, recipe),
          const SizedBox(height: 12),
          _buildStepsCard(context, recipe),
          const SizedBox(height: 12),
          _buildSourceCard(context, recipe),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _isSaving ? null : _showMealTypeDialog,
            icon: _isSaving
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : const Icon(Icons.add),
            label: Text(
              _isSaving ? 'Добавление...' : 'Добавить рецепт в дневник',
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildMainCard(
      BuildContext context,
      Recipe recipe,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              recipe.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(recipe.description),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(recipe.category),
                  avatar: const Icon(Icons.restaurant_menu),
                ),
                Chip(
                  label: Text(recipe.goal),
                  avatar: const Icon(Icons.flag),
                ),
                Chip(
                  label: Text('${recipe.prepMinutes} мин'),
                  avatar: const Icon(Icons.timer),
                ),
                Chip(
                  label: Text('${recipe.servings} порц.'),
                  avatar: const Icon(Icons.people),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionCard(
      BuildContext context,
      Recipe recipe,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Пищевая ценность',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _buildInfoRow('Калории', '${recipe.calories.round()} ккал'),
            _buildInfoRow('Белки', '${recipe.protein.toStringAsFixed(1)} г'),
            _buildInfoRow('Жиры', '${recipe.fat.toStringAsFixed(1)} г'),
            _buildInfoRow('Углеводы', '${recipe.carbs.toStringAsFixed(1)} г'),
          ],
        ),
      ),
    );
  }

  Widget _buildIngredientsCard(
      BuildContext context,
      Recipe recipe,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ингредиенты',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...recipe.ingredients.map(
                  (ingredient) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• '),
                    Expanded(child: Text(ingredient)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepsCard(
      BuildContext context,
      Recipe recipe,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Приготовление',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...recipe.steps.asMap().entries.map(
                  (entry) {
                final index = entry.key + 1;
                final step = entry.value;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$index. '),
                      Expanded(child: Text(step)),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceCard(
      BuildContext context,
      Recipe recipe,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                recipe.note.isEmpty
                    ? recipe.sourceName
                    : '${recipe.sourceName}\n${recipe.note}',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Future<void> _showMealTypeDialog() async {
    final selectedMealType = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text('Выберите приём пищи'),
          children: mealTypes.map((mealType) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.pop(dialogContext, mealType);
              },
              child: Text(mealType),
            );
          }).toList(),
        );
      },
    );

    if (selectedMealType == null) {
      return;
    }

    await _addRecipeToDiary(selectedMealType);
  }

  Future<void> _addRecipeToDiary(String mealType) async {
    final recipe = widget.recipe;

    setState(() {
      _isSaving = true;
    });

    final product = FoodProduct(
      id: recipe.id,
      name: recipe.name,
      calories: recipe.calories,
      protein: recipe.protein,
      fat: recipe.fat,
      carbs: recipe.carbs,
    );

    final success = await context.read<DiaryCubit>().addEntry(
      product: product,
      amount: 100,
      mealType: mealType,
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Рецепт добавлен в дневник'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось добавить рецепт в дневник'),
        ),
      );
    }
  }
}