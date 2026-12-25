import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/recipe_cubit.dart';
import '../widgets/hf_ui.dart';

class CreateRecipeScreen extends StatefulWidget {
  const CreateRecipeScreen({super.key});

  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _prepMinutesController = TextEditingController(text: '15');
  final _servingsController = TextEditingController(text: '1');

  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _fatController = TextEditingController();
  final _carbsController = TextEditingController();

  final _ingredientsController = TextEditingController();
  final _stepsController = TextEditingController();

  bool _isSaving = false;

  String _category = 'Завтрак';

  static const List<String> categories = [
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _prepMinutesController.dispose();
    _servingsController.dispose();

    _caloriesController.dispose();
    _proteinController.dispose();
    _fatController.dispose();
    _carbsController.dispose();

    _ingredientsController.dispose();
    _stepsController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Создать рецепт'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const HfSection('Основная информация', icon: Icons.restaurant_menu_rounded),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Название рецепта',
              ),
              validator: _validateRequired,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Описание',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(
                labelText: 'Категория',
              ),
              items: categories.map((category) {
                return DropdownMenuItem(
                  value: category,
                  child: Text(category),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _category = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _prepMinutesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Время',
                      suffixText: 'мин',
                    ),
                    validator: _validatePositiveInt,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _servingsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Порций',
                    ),
                    validator: _validatePositiveInt,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const HfSection('Пищевая ценность на 100 г', icon: Icons.local_fire_department_outlined),
            const SizedBox(height: 12),
            TextFormField(
              controller: _caloriesController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Калории',
                suffixText: 'ккал',
              ),
              validator: _validatePositiveOrZero,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _proteinController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Белки', suffixText: 'г', prefixIcon: Icon(Icons.egg_alt_outlined)),
              validator: _validatePositiveOrZero,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _fatController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Жиры', suffixText: 'г', prefixIcon: Icon(Icons.water_drop_outlined)),
              validator: _validatePositiveOrZero,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _carbsController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Углеводы', suffixText: 'г', prefixIcon: Icon(Icons.grass_rounded)),
              validator: _validatePositiveOrZero,
            ),
            const SizedBox(height: 24),
            const HfSection('Состав и приготовление', icon: Icons.soup_kitchen_outlined),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ingredientsController,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Ингредиенты',
                helperText: 'Каждый ингредиент с новой строки',
                helperMaxLines: 2,
              ),
              validator: _validateRequired,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _stepsController,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Шаги приготовления',
                helperText: 'Каждый шаг с новой строки',
                helperMaxLines: 2,
              ),
              validator: _validateRequired,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveRecipe,
              icon: _isSaving
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.save),
              label: Text(_isSaving ? 'Сохранение...' : 'Сохранить рецепт'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Future<void> _saveRecipe() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final success = await context.read<RecipeCubit>().createRecipe(
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _category,
      prepMinutes: _parseInt(_prepMinutesController.text),
      servings: _parseInt(_servingsController.text),
      calories: _parseDouble(_caloriesController.text),
      protein: _parseDouble(_proteinController.text),
      fat: _parseDouble(_fatController.text),
      carbs: _parseDouble(_carbsController.text),
      ingredients: _splitLines(_ingredientsController.text),
      steps: _splitLines(_stepsController.text),
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Рецепт создан'),
        ),
      );

      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось создать рецепт'),
        ),
      );
    }
  }

  String? _validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

    return null;
  }

  String? _validatePositiveOrZero(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

    final number = double.tryParse(value.replaceAll(',', '.'));

    if (number == null || !number.isFinite) return 'Введите число';
    if (number < 0) {
      return 'Значение не может быть отрицательным';
    }

    return null;
  }

  String? _validatePositiveInt(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

    final number = _parseInt(value);

    if (number <= 0) {
      return 'Введите число больше 0';
    }

    return null;
  }

  List<String> _splitLines(String value) {
    return value
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  int _parseInt(String value) {
    return int.tryParse(value.trim()) ?? 0;
  }

  double _parseDouble(String value) {
    return double.tryParse(value.replaceAll(',', '.')) ?? 0;
  }
}
