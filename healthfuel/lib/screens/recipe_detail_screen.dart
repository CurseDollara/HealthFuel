import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../cubit/recipe_cubit.dart';
import '../widgets/allergen_notice.dart';
import '../widgets/hf_ui.dart';
import '../models/food_product.dart';
import '../models/recipe.dart';
import '../repositories/recipe_repository.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;
  final String? initialMealType;
  final bool returnOnAdd;

  const RecipeDetailScreen({
    super.key,
    required this.recipe,
    this.initialMealType,
    this.returnOnAdd = false,
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  bool _isSaving = false;
  bool _favoriteSaving = false;
  bool? _favoriteOverride;
  late Future<Recipe> _recipeFuture;

  @override
  void initState() {
    super.initState();
    _recipeFuture = _loadRecipe();
  }

  Future<Recipe> _loadRecipe() {
    return context.read<RecipeRepository>().getRecipeById(widget.recipe.id);
  }

  void _retry() {
    setState(() {
      _recipeFuture = _loadRecipe();
    });
  }

  static const List<String> mealTypes = [
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Recipe>(
      future: _recipeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.recipe.name)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.recipe.name)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Не удалось загрузить рецепт.\n${snapshot.error ?? ''}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _retry,
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return _buildRecipe(context, snapshot.data!);
      },
    );
  }

  Widget _buildRecipe(BuildContext context, Recipe recipe) => Scaffold(
    appBar: AppBar(
      title: const Text('Рецепт'),
      actions: [
        IconButton(
          tooltip: (_favoriteOverride ?? recipe.isFavorite) ? 'Убрать из избранного' : 'В избранное',
          icon: Icon((_favoriteOverride ?? recipe.isFavorite) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: (_favoriteOverride ?? recipe.isFavorite) ? HfColors.red : HfColors.muted),
          onPressed: _favoriteSaving ? null : () => _toggleFavorite(recipe),
        ),
      ],
    ),
    bottomNavigationBar: Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(color: HfColors.surface, border: Border(top: BorderSide(color: HfColors.border))),
      child: SafeArea(top: false, child: FilledButton.icon(
        onPressed: _isSaving ? null : () => _showMealTypeDialog(recipe),
        icon: _isSaving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.add_rounded),
        label: Text(_isSaving ? 'Добавление...' : 'Добавить в дневник'),
      )),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        _buildMainCard(context, recipe),
        AllergenNotice(possible: recipe.possibleAllergens),
        HfNutritionPanel(title: 'Пищевая ценность на 100 г',
          calories: recipe.calories, protein: recipe.protein, fat: recipe.fat,
          carbs: recipe.carbs, estimated: recipe.nutritionEstimated),
        if (recipe.nutritionEstimated) Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 3, right: 3),
          child: Text('Приблизительно: исходная порция принята за ${recipe.assumedServingWeight} г.',
            style: Theme.of(context).textTheme.bodySmall),
        ),
        if (recipe.nutritionInconsistent) const Card(child: Padding(
          padding: EdgeInsets.all(14), child: Text('Расчёт не согласуется с условной массой. Значения могут быть существенно неточными.'))),
        _buildIngredientsCard(context, recipe),
        _buildStepsCard(context, recipe),
        _buildSourceLine(context, recipe),
      ],
    ),
  );

  Future<void> _toggleFavorite(Recipe recipe) async {
    final next = !(_favoriteOverride ?? recipe.isFavorite);
    setState(() => _favoriteSaving = true);
    try {
      await context.read<RecipeCubit>().setFavorite(recipe.id, next);
      if (mounted) setState(() => _favoriteOverride = next);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _favoriteSaving = false);
    }
  }

  Widget _buildMainCard(BuildContext context, Recipe recipe) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      color: mealBackground(recipe.category),
    ),
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      HfIconTile(mealIcon(recipe.category), size: 74,
        color: mealColor(recipe.category), background: HfColors.surface),
      const SizedBox(height: 14),
      Text(recipe.name, style: Theme.of(context).textTheme.headlineMedium),
      if (recipe.description.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(recipe.description, style: Theme.of(context).textTheme.bodyMedium),
      ],
      const SizedBox(height: 13),
      Wrap(spacing: 12, runSpacing: 8, children: [
        _meta(Icons.restaurant_menu_rounded, recipe.category),
        _meta(Icons.schedule_rounded, '${recipe.prepMinutes} мин'),
        _meta(Icons.groups_outlined, '${recipe.servings} порц. при готовке'),
      ]),
    ]),
  );

  Widget _meta(IconData icon, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 17, color: HfColors.muted),
    const SizedBox(width: 5),
    Text(label, style: const TextStyle(fontSize: 12, color: HfColors.ink, fontWeight: FontWeight.w600)),
  ]);

  Widget _buildIngredientsCard(BuildContext context, Recipe recipe) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const HfSection('Ингредиенты', icon: Icons.shopping_basket_outlined),
        Text('На ${recipe.servings} порц. при приготовлении', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        for (var i = 0; i < recipe.ingredients.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.circle_outlined, size: 15, color: HfColors.green),
              const SizedBox(width: 10),
              Expanded(child: Text(recipe.ingredients[i])),
            ]),
          ),
        ],
      ],
    )),
  );

  Widget _buildStepsCard(BuildContext context, Recipe recipe) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const HfSection('Приготовление', icon: Icons.soup_kitchen_outlined),
        for (var i = 0; i < recipe.steps.length; i++)
          Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 13, backgroundColor: HfColors.greenLight,
                child: Text('${i + 1}', style: const TextStyle(color: HfColors.green, fontWeight: FontWeight.w700, fontSize: 13))),
              const SizedBox(width: 10),
              Expanded(child: Text(recipe.steps[i], style: const TextStyle(height: 1.45))),
            ],
          )),
      ],
    )),
  );

  Widget _buildSourceLine(BuildContext context, Recipe recipe) {
    if (recipe.sourceName.isEmpty) return const SizedBox.shrink();

    final style = Theme.of(context).textTheme.bodySmall;
    if (recipe.sourceUrl.isEmpty && recipe.sourceLicense.isEmpty) {
      return Text('Источник: ${recipe.sourceName}', style: style);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
          alignment: Alignment.centerLeft,
        ),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Источник рецепта'),
            content: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(recipe.sourceName),
                if (recipe.sourceLicense.isNotEmpty)
                  const Text('Адаптировано для HealthFuel.'),
                if (recipe.sourceUrl.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SelectableText(recipe.sourceUrl),
                ],
                if (recipe.sourceLicense.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SelectableText(recipe.sourceLicense),
                ],
              ],
            )),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Закрыть'),
              ),
            ],
          ),
        ),
        child: Text('Источник: ${recipe.sourceName}', style: style),
      ),
    );
  }

  Future<void> _showMealTypeDialog(Recipe recipe) async {
    final form = GlobalKey<FormState>();
    String amountText = '';
    String mealType = mealTypes.contains(widget.initialMealType)
        ? widget.initialMealType!
        : mealTypes.contains(recipe.category) ? recipe.category : 'Обед';
    final selected = await showModalBottomSheet<bool>(
      context: context, showDragHandle: true, isScrollControlled: true, useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(builder: (_, setSheetState) {
        final grams = double.tryParse(amountText.replaceAll(',', '.'));
        final valid = grams != null && grams.isFinite && grams > 0 && grams <= 10000;
        final factor = valid ? grams! / 100 : 0.0;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
          child: SafeArea(top: false, child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Form(key: form, child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text('Добавить блюдо', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 5),
                Text(recipe.name, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  value: mealType,
                  decoration: const InputDecoration(labelText: 'Приём пищи', prefixIcon: Icon(Icons.restaurant_outlined)),
                  items: mealTypes.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                  onChanged: (value) { if (value != null) setSheetState(() => mealType = value); },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Вес блюда', suffixText: 'г', prefixIcon: Icon(Icons.scale_outlined)),
                  onChanged: (value) => setSheetState(() => amountText = value),
                  validator: (_) => valid ? null : 'Введите вес от 0 до 10000 г (больше 0)',
                ),
                if (valid) ...[
                  const SizedBox(height: 14),
                  HfNutritionPanel(title: 'На указанный вес', calories: recipe.calories * factor,
                    protein: recipe.protein * factor, fat: recipe.fat * factor, carbs: recipe.carbs * factor,
                    estimated: recipe.nutritionEstimated),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () { if (form.currentState!.validate()) Navigator.pop(sheetContext, true); },
                  icon: const Icon(Icons.check_rounded), label: const Text('Добавить в дневник'),
                ),
              ],
            )),
          )),
        );
      }),
    );
    final grams = double.tryParse(amountText.replaceAll(',', '.'));
    if (!mounted || selected != true || grams == null) return;
    await _addRecipeToDiary(recipe, mealType, grams);
  }

  Future<void> _addRecipeToDiary(Recipe recipe, String mealType, double grams) async {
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
      amount: grams,
      recipeId: recipe.id,
      mealType: mealType,
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (success) {
      if (widget.returnOnAdd) {
        Navigator.pop(context, true);
        return;
      }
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
