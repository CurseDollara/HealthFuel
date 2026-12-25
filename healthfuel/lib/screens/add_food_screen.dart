import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../models/food_product.dart';
import '../models/recipe.dart';
import '../repositories/recipe_repository.dart';
import '../widgets/allergen_notice.dart';
import '../widgets/hf_ui.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key, this.initialMealType});
  final String? initialMealType;

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

/// A single diary catalogue, with the original IDs retained for saving.
class _FoodChoice {
  final FoodProduct product;
  final Recipe? recipe;
  const _FoodChoice(this.product, {this.recipe});

  factory _FoodChoice.fromRecipe(Recipe recipe) => _FoodChoice(
    FoodProduct(id: recipe.id, name: recipe.name,
      calories: recipe.calories, protein: recipe.protein,
      fat: recipe.fat, carbs: recipe.carbs, allergens: recipe.possibleAllergens),
    recipe: recipe,
  );
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _amountController = TextEditingController(text: '100');
  bool _loadingProducts = false;
  bool _loadingRecipes = false;
  bool _loadingMore = false;
  bool _selecting = false;
  bool _isSaving = false;
  bool _searched = false;
  int _generation = 0;
  String _activeQuery = '';
  String? _productError, _recipeError;
  int? _nextRecipeOffset;
  String _selectedMealType = 'Завтрак';
  FoodProduct? _selectedProduct;
  Recipe? _selectedRecipe;
  List<FoodProduct> _products = [];
  List<Recipe> _recipes = [];
  static const mealTypes = ['Завтрак', 'Обед', 'Ужин', 'Перекус'];

  bool get _isSearching => _loadingProducts || _loadingRecipes;
  bool _current(int generation) => mounted && generation == _generation;

  @override
  void initState() {
    super.initState();
    if (mealTypes.contains(widget.initialMealType)) {
      _selectedMealType = widget.initialMealType!;
    }
    _amountController.addListener(_amountChanged);
  }

  void _amountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    _amountController.removeListener(_amountChanged);
    _amountController.dispose();
    super.dispose();
  }

  String _normalize(String value) => value.trim().toLowerCase().replaceAll('ё', 'е');
  int _rank(String name) {
    final query = _normalize(_activeQuery);
    final value = _normalize(name);
    if (value == query) return 0;
    if (value.startsWith(query)) return 1;
    if (query.split(RegExp(r'\s+')).every(value.contains)) return 2;
    return 3;
  }

  List<_FoodChoice> get _choices {
    final result = [
      for (final product in _products) _FoodChoice(product),
      for (final recipe in _recipes) _FoodChoice.fromRecipe(recipe),
    ];
    result.sort((a, b) {
      final rank = _rank(a.product.name).compareTo(_rank(b.product.name));
      if (rank != 0) return rank;
      final name = _normalize(a.product.name).compareTo(_normalize(b.product.name));
      return name != 0 ? name : a.product.id.compareTo(b.product.id);
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final product = _selectedProduct;
    final recipe = _selectedRecipe;
    final rawAmount = _parseDouble(_amountController.text);
    final amount = rawAmount.isFinite && rawAmount > 0 && rawAmount <= 10000 ? rawAmount : 0.0;
    final multiplier = amount / 100;
    final choices = _choices;
    final busy = _isSearching || _selecting;
    return Scaffold(
      appBar: AppBar(title: const Text('Добавить в дневник')),
      bottomNavigationBar: product == null ? null : Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(color: HfColors.surface, border: Border(top: BorderSide(color: HfColors.border))),
        child: SafeArea(top: false, child: FilledButton.icon(
          onPressed: _isSaving ? null : _saveEntry,
          icon: _isSaving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded),
          label: Text(_isSaving ? 'Сохранение...' : 'Добавить в дневник'),
        )),
      ),
      body: Form(key: _formKey, child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
        children: [
          if (product == null) ...[
            TextFormField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              maxLength: 200,
              decoration: InputDecoration(
                hintText: 'Название еды', counterText: '',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: 'Найти', onPressed: busy ? null : _searchFoods,
                ),
              ),
              onFieldSubmitted: (_) { if (!busy) _searchFoods(); },
            ),
            const SizedBox(height: 9),
            Row(children: [
              Expanded(child: FilledButton.icon(
                onPressed: busy ? null : _searchFoods,
                icon: _isSearching ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search_rounded),
                label: const Text('Найти'),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: busy || _loadingMore ? null : _showManualProductDialog,
                icon: const Icon(Icons.add_rounded), label: const Text('Своё'),
              )),
            ]),
            const SizedBox(height: 12),
            if (busy) const LinearProgressIndicator(),
            if (choices.isNotEmpty) ...[
              const SizedBox(height: 10),
              const HfSection('Результаты'),
              for (final item in choices) _foodCard(item),
            ],
            if (_loadingMore) const Center(child: CircularProgressIndicator())
            else if (_nextRecipeOffset != null && choices.isNotEmpty)
              OutlinedButton(onPressed: busy ? null : _loadMore, child: const Text('Показать ещё')),
            if (_productError != null || _recipeError != null)
              Card(child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: const Text('Часть каталога недоступна'),
                subtitle: Text([if (_productError != null) 'Поиск продуктов', if (_recipeError != null) 'Поиск рецептов'].join(' · ')),
                trailing: IconButton(tooltip: 'Повторить поиск', icon: const Icon(Icons.refresh), onPressed: busy ? null : _searchFoods),
              )),
            if (!busy && choices.isEmpty && _productError == null && _recipeError == null)
              HfEmpty(icon: Icons.search_rounded,
                title: _searched ? 'Ничего не найдено' : 'Что вы ели?',
                message: _searched ? 'Попробуйте другое название или добавьте свою позицию.' : 'Найдите продукт или готовое блюдо.'),
          ] else ...[
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
              const HfIconTile(Icons.restaurant_rounded, size: 54),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(product.name, style: Theme.of(context).textTheme.titleMedium),
                if (product.brand.isNotEmpty) Text(product.brand, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Text('${recipe?.nutritionEstimated == true ? '≈ ' : ''}${hfNumber(product.calories, 0)} ккал / 100 г', style: Theme.of(context).textTheme.bodySmall),
              ])),
              IconButton(tooltip: 'Выбрать другое', icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: _isSaving ? null : () => setState(() { _selectedProduct = null; _selectedRecipe = null; })),
            ]))),
            if (product.source == 'open_food_facts')
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text('Open Food Facts · openfoodfacts.org · ODbL 1.0',
                  style: TextStyle(fontSize: 12, color: HfColors.muted)),
              ),
            AllergenNotice(possible: product.allergens, traces: product.traceAllergens),
            const SizedBox(height: 6),
            const HfSection('Количество и приём пищи'),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Количество', suffixText: 'г', prefixIcon: Icon(Icons.scale_outlined)),
              validator: (value) {
                final a = _parseDouble(value ?? '');
                return a.isFinite && a > 0 && a <= 10000 ? null : 'Введите корректный вес';
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedMealType,
              decoration: const InputDecoration(labelText: 'Приём пищи', prefixIcon: Icon(Icons.restaurant_menu_rounded)),
              items: mealTypes.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
              onChanged: _isSaving ? null : (value) { if (value != null) setState(() => _selectedMealType = value); },
            ),
            const SizedBox(height: 14),
            HfNutritionPanel(title: 'На указанный вес', estimated: recipe?.nutritionEstimated == true,
              calories: product.calories * multiplier, protein: product.protein * multiplier,
              fat: product.fat * multiplier, carbs: product.carbs * multiplier),
          ],
        ],
      )),
    );
  }

  Widget _foodCard(_FoodChoice item) {
    final p = item.product;
    return Card(child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      leading: const HfIconTile(Icons.restaurant_rounded),
      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${p.brand.isNotEmpty ? "${p.brand} · " : ""}${item.recipe?.nutritionEstimated == true ? "≈ " : ""}${hfNumber(p.calories, 0)} ккал / 100 г\nБ ${hfNumber(p.protein)} · Ж ${hfNumber(p.fat)} · У ${hfNumber(p.carbs)} г'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: _selecting ? null : () => _select(item),
    ));
  }

  Future<void> _select(_FoodChoice item) async {
    FocusScope.of(context).unfocus();
    if (item.recipe == null) {
      setState(() { _selectedProduct = item.product; _selectedRecipe = null; });
      return;
    }
    final generation = _generation;
    final repo = context.read<RecipeRepository>();
    setState(() => _selecting = true);
    try {
      // Cards contain nutrition only. Fetch full details for allergen warnings.
      final recipe = await repo.getRecipeById(item.recipe!.id);
      if (!_current(generation)) return;
      setState(() { _selectedRecipe = recipe; _selectedProduct = _FoodChoice.fromRecipe(recipe).product; });
    } catch (error) {
      if (_current(generation)) _showMessage('Не удалось загрузить блюдо: $error');
    } finally {
      if (_current(generation)) setState(() => _selecting = false);
    }
  }

  Future<void> _searchFoods() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) { _showMessage('Введите название'); return; }
    if (query.length > 200) { _showMessage('Слишком длинное название'); return; }
    FocusScope.of(context).unfocus();
    final generation = ++_generation;
    final diary = context.read<DiaryCubit>();
    final recipes = context.read<RecipeRepository>();
    setState(() {
      _activeQuery = query; _searched = true;
      _products = []; _recipes = []; _nextRecipeOffset = null;
      _selectedProduct = null; _selectedRecipe = null;
      _loadingProducts = true; _loadingRecipes = true; _loadingMore = false; _selecting = false;
      _productError = null; _recipeError = null;
    });
    // Start both requests independently; the faster results appear immediately.
    await Future.wait<void>([
      _fetchProducts(diary, query, generation),
      _fetchRecipes(recipes, query, generation),
    ]);
  }

  Future<void> _fetchProducts(DiaryCubit diary, String query, int generation) async {
    try {
      final products = await diary.searchProducts(query);
      if (_current(generation)) setState(() => _products = products);
    } catch (_) {
      if (_current(generation)) setState(() => _productError = 'Ошибка поиска');
    } finally {
      if (_current(generation)) setState(() => _loadingProducts = false);
    }
  }

  Future<void> _fetchRecipes(RecipeRepository repo, String query, int generation, {int offset = 0}) async {
    try {
      final page = await repo.getRecipes(query: query, limit: 20, offset: offset);
      if (!_current(generation)) return;
      setState(() {
        final byId = <String, Recipe>{for (final recipe in _recipes) recipe.id: recipe,
          for (final recipe in page.items) recipe.id: recipe};
        _recipes = byId.values.toList(); _nextRecipeOffset = page.nextOffset;
      });
    } catch (_) {
      if (_current(generation)) setState(() => _recipeError = 'Ошибка поиска');
    } finally {
      if (_current(generation)) setState(() { _loadingRecipes = false; _loadingMore = false; });
    }
  }

  Future<void> _loadMore() async {
    final offset = _nextRecipeOffset;
    if (offset == null || _loadingMore) return;
    setState(() { _loadingMore = true; _recipeError = null; });
    await _fetchRecipes(context.read<RecipeRepository>(), _activeQuery, _generation, offset: offset);
  }

  Future<void> _showManualProductDialog() async {
    final manualFormKey = GlobalKey<FormState>();

    var name = _searchController.text.trim();
    var calories = '';
    var protein = '';
    var fat = '';
    var carbs = '';

    var isCreating = false;

    final product = await showDialog<FoodProduct>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Добавить свою позицию'),
              content: SingleChildScrollView(
                child: Form(
                  key: manualFormKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        initialValue: name,
                        onChanged: (value) => name = value,
                        decoration: const InputDecoration(
                          labelText: 'Название',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Введите название';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: calories,
                        onChanged: (value) => calories = value,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Калории на 100 г',
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: protein,
                        onChanged: (value) => protein = value,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Белки на 100 г',
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: fat,
                        onChanged: (value) => fat = value,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Жиры на 100 г',
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: carbs,
                        onChanged: (value) => carbs = value,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Углеводы на 100 г',
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isCreating
                      ? null
                      : () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: isCreating
                      ? null
                      : () async {
                    if (!manualFormKey.currentState!.validate()) {
                      return;
                    }

                    setDialogState(() {
                      isCreating = true;
                    });

                    try {
                      final createdProduct =
                      await context.read<DiaryCubit>().createProduct(
                        name: name.trim(),
                        calories:
                        _parseDouble(calories),
                        protein:
                        _parseDouble(protein),
                        fat: _parseDouble(fat),
                        carbs: _parseDouble(carbs),
                      );

                      if (!dialogContext.mounted) return;

                      Navigator.pop(dialogContext, createdProduct);
                    } catch (error) {
                      if (!dialogContext.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(error.toString()),
                        ),
                      );

                      setDialogState(() {
                        isCreating = false;
                      });
                    }
                  },
                  child: isCreating
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Сохранить'),
                ),
              ],
            );
          },
        );
      },
    );


    if (product == null || !mounted) {
      return;
    }

    setState(() {
      _products = [product];
      _recipes = [];
      _nextRecipeOffset = null;
      _selectedRecipe = null;
      _selectedProduct = product;
      _searchController.text = product.name;
    });

    _showMessage('Позиция добавлена в каталог');
  }

  Future<void> _saveEntry() async {
    if (_selectedProduct == null) {
      _showMessage('Сначала выберите позицию из каталога');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final success = await context.read<DiaryCubit>().addEntry(
      product: _selectedProduct!,
      amount: _parseDouble(_amountController.text),
      mealType: _selectedMealType,
      recipeId: _selectedRecipe?.id,
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (success) {
      Navigator.pop(context);
    } else {
      _showMessage('Не удалось добавить запись в дневник');
    }
  }

  String? _validatePositiveOrZero(String? value) {
    final number = double.tryParse((value ?? '').replaceAll(',', '.'));

    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

    if (number == null || !number.isFinite) return 'Введите число';
    if (number < 0) {
      return 'Значение не может быть отрицательным';
    }

    return null;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  double _parseDouble(String value) {
    return double.tryParse(value.replaceAll(',', '.')) ?? 0;
  }
}
