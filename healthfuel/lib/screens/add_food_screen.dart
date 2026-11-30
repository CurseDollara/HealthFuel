import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../models/food_product.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key});

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _formKey = GlobalKey<FormState>();

  final _searchController = TextEditingController();
  final _amountController = TextEditingController(text: '100');

  bool _isSearching = false;
  bool _isSaving = false;

  String _selectedMealType = 'Завтрак';
  FoodProduct? _selectedProduct;
  List<FoodProduct> _products = [];

  static const List<String> mealTypes = [
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  void initState() {
    super.initState();

    _amountController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _amountController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = _selectedProduct;
    final amount = _parseDouble(_amountController.text);
    final multiplier = amount / 100;

    final totalCalories = product == null ? 0.0 : product.calories * multiplier;
    final totalProtein = product == null ? 0.0 : product.protein * multiplier;
    final totalFat = product == null ? 0.0 : product.fat * multiplier;
    final totalCarbs = product == null ? 0.0 : product.carbs * multiplier;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Добавить продукт'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Поиск продукта в базе',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Название продукта',
                hintText: 'Например: овсянка',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _isSearching ? null : _searchProducts,
                ),
              ),
              onFieldSubmitted: (_) {
                if (!_isSearching) {
                  _searchProducts();
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isSearching ? null : _searchProducts,
                    icon: _isSearching
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Icon(Icons.search),
                    label: Text(_isSearching ? 'Поиск...' : 'Найти'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showManualProductDialog,
                    icon: const Icon(Icons.edit),
                    label: const Text('Добавить новый продукт'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_products.isNotEmpty) _buildProductsList(),
            if (_selectedProduct != null) ...[
              const SizedBox(height: 16),
              _buildSelectedProductCard(_selectedProduct!),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Количество',
                  suffixText: 'г',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = _parseDouble(value ?? '');

                  if (amount <= 0) {
                    return 'Введите количество больше 0';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedMealType,
                decoration: const InputDecoration(
                  labelText: 'Приём пищи',
                  border: OutlineInputBorder(),
                ),
                items: mealTypes.map((mealType) {
                  return DropdownMenuItem(
                    value: mealType,
                    child: Text(mealType),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _selectedMealType = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              _buildNutritionPreview(
                context: context,
                calories: totalCalories,
                protein: totalProtein,
                fat: totalFat,
                carbs: totalCarbs,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveEntry,
                icon: _isSaving
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.check),
                label: Text(_isSaving ? 'Сохранение...' : 'Добавить в дневник'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProductsList() {
    return Card(
      child: Column(
        children: [
          const ListTile(
            title: Text('Найденные продукты'),
            subtitle: Text('Выберите продукт из базы'),
          ),
          ..._products.map((product) {
            final isSelected = _selectedProduct?.id == product.id;

            return RadioListTile<FoodProduct>(
              value: product,
              groupValue: _selectedProduct,
              title: Text(product.name),
              subtitle: Text(
                '${product.calories.round()} ккал на 100 г • '
                    '${product.protein.toStringAsFixed(1)} Б / '
                    '${product.fat.toStringAsFixed(1)} Ж / '
                    '${product.carbs.toStringAsFixed(1)} У',
              ),
              selected: isSelected,
              onChanged: (value) {
                setState(() {
                  _selectedProduct = value;
                });
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSelectedProductCard(FoodProduct product) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.restaurant),
        title: Text(product.name),
        subtitle: Text(
          '${product.calories.round()} ккал на 100 г',
        ),
      ),
    );
  }

  Widget _buildNutritionPreview({
    required BuildContext context,
    required double calories,
    required double protein,
    required double fat,
    required double carbs,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Пищевая ценность порции',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _buildPreviewRow('Калории', '${calories.round()} ккал'),
            _buildPreviewRow('Белки', '${protein.toStringAsFixed(1)} г'),
            _buildPreviewRow('Жиры', '${fat.toStringAsFixed(1)} г'),
            _buildPreviewRow('Углеводы', '${carbs.toStringAsFixed(1)} г'),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewRow(String title, String value) {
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

  Future<void> _searchProducts() async {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      _showMessage('Введите название продукта');
      return;
    }

    setState(() {
      _isSearching = true;
      _products = [];
      _selectedProduct = null;
    });

    try {
      final products = await context.read<DiaryCubit>().searchProducts(query);

      if (!mounted) return;

      if (products.isEmpty) {
        _showMessage(
          'Продукт "$query" не найден. Можно добавить его вручную.',
        );
      }

      setState(() {
        _products = products;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _showManualProductDialog() async {
    final manualFormKey = GlobalKey<FormState>();

    final nameController = TextEditingController(
      text: _searchController.text.trim(),
    );
    final caloriesController = TextEditingController();
    final proteinController = TextEditingController();
    final fatController = TextEditingController();
    final carbsController = TextEditingController();

    var isCreating = false;

    final product = await showDialog<FoodProduct>(
      context: context,
      barrierDismissible: !isCreating,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Добавить продукт вручную'),
              content: SingleChildScrollView(
                child: Form(
                  key: manualFormKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Название',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Введите название продукта';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: caloriesController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Калории на 100 г',
                          border: OutlineInputBorder(),
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: proteinController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Белки на 100 г',
                          border: OutlineInputBorder(),
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: fatController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Жиры на 100 г',
                          border: OutlineInputBorder(),
                        ),
                        validator: _validatePositiveOrZero,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: carbsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Углеводы на 100 г',
                          border: OutlineInputBorder(),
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
                        name: nameController.text.trim(),
                        calories:
                        _parseDouble(caloriesController.text),
                        protein:
                        _parseDouble(proteinController.text),
                        fat: _parseDouble(fatController.text),
                        carbs: _parseDouble(carbsController.text),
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

    nameController.dispose();
    caloriesController.dispose();
    proteinController.dispose();
    fatController.dispose();
    carbsController.dispose();

    if (product == null || !mounted) {
      return;
    }

    setState(() {
      _products = [product];
      _selectedProduct = product;
      _searchController.text = product.name;
    });

    _showMessage('Продукт добавлен в базу');
  }

  Future<void> _saveEntry() async {
    if (_selectedProduct == null) {
      _showMessage('Сначала выберите продукт из базы');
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
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (success) {
      Navigator.pop(context);
    } else {
      _showMessage('Не удалось добавить продукт в дневник');
    }
  }

  String? _validatePositiveOrZero(String? value) {
    final number = _parseDouble(value ?? '');

    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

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