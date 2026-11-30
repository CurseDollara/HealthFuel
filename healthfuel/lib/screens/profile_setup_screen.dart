import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/user_profile.dart';

class ProfileSetupScreen extends StatefulWidget {
  final UserProfile? existingProfile;

  const ProfileSetupScreen({
    super.key,
    this.existingProfile,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  final _nameController = TextEditingController();
  final _ageController = TextEditingController(text: '21');
  final _heightController = TextEditingController(text: '175');
  final _weightController = TextEditingController(text: '70');
  final _targetWeightController = TextEditingController();
  final _mealsPerDayController = TextEditingController(text: '4');
  final _waterGoalController = TextEditingController(text: '2000');

  String _gender = 'Мужской';
  String _activityLevel = 'Умеренный';
  String _goal = 'Похудение';
  String _dietType = 'Нет';

  final List<String> _selectedAllergens = [];

  static const allergens = [
    'Орехи',
    'Молоко',
    'Яйца',
    'Рыба',
    'Соя',
    'Глютен',
  ];

  @override
  void initState() {
    super.initState();

    final profile = widget.existingProfile;

    if (profile != null) {
      _nameController.text = profile.name;
      _ageController.text = profile.age.toString();
      _heightController.text = profile.height.toString();
      _weightController.text = profile.weight.toString();

      if (profile.targetWeight != null) {
        _targetWeightController.text = profile.targetWeight.toString();
      }

      _mealsPerDayController.text = profile.mealsPerDay.toString();
      _waterGoalController.text = profile.waterGoalMl.toString();

      _gender = profile.gender;
      _activityLevel = profile.activityLevel;
      _goal = profile.goal;
      _dietType = profile.dietType;
      _selectedAllergens.addAll(profile.allergens);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _targetWeightController.dispose();
    _mealsPerDayController.dispose();
    _waterGoalController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingProfile != null;

    return BlocListener<ProfileCubit, ProfileState>(
      listener: (context, state) {
        if (state is ProfileFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
            ),
          );
        }

        if (state is ProfileLoaded && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? 'Редактирование профиля' : 'Настройка профиля'),
        ),
        body: BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, state) {
            final isLoading = state is ProfileLoading || _isSaving;

            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Основные данные',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Имя пользователя',
                      border: OutlineInputBorder(),
                    ),
                    validator: _requiredValidator,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _gender,
                    decoration: const InputDecoration(
                      labelText: 'Пол',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Мужской',
                        child: Text('Мужской'),
                      ),
                      DropdownMenuItem(
                        value: 'Женский',
                        child: Text('Женский'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _gender = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Возраст',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final age = _parseInt(value ?? '');

                      if (age < 1 || age > 120) {
                        return 'Введите возраст от 1 до 120';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _heightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Рост',
                      suffixText: 'см',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final height = _parseDouble(value ?? '');

                      if (height < 100 || height > 250) {
                        return 'Введите рост от 100 до 250 см';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _weightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Текущий вес',
                      suffixText: 'кг',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final weight = _parseDouble(value ?? '');

                      if (weight < 30 || weight > 300) {
                        return 'Введите вес от 30 до 300 кг';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _targetWeightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Целевой вес',
                      suffixText: 'кг',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Цели и питание',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _activityLevel,
                    decoration: const InputDecoration(
                      labelText: 'Уровень активности',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Сидячий',
                        child: Text('Сидячий'),
                      ),
                      DropdownMenuItem(
                        value: 'Умеренный',
                        child: Text('Умеренный'),
                      ),
                      DropdownMenuItem(
                        value: 'Высокий',
                        child: Text('Высокий'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _activityLevel = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _goal,
                    decoration: const InputDecoration(
                      labelText: 'Цель',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Похудение',
                        child: Text('Похудение'),
                      ),
                      DropdownMenuItem(
                        value: 'Поддержание веса',
                        child: Text('Поддержание веса'),
                      ),
                      DropdownMenuItem(
                        value: 'Набор массы',
                        child: Text('Набор массы'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _goal = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _dietType,
                    decoration: const InputDecoration(
                      labelText: 'Тип питания',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Нет',
                        child: Text('Нет'),
                      ),
                      DropdownMenuItem(
                        value: 'Вегетарианство',
                        child: Text('Вегетарианство'),
                      ),
                      DropdownMenuItem(
                        value: 'Безглютеновая',
                        child: Text('Безглютеновая'),
                      ),
                      DropdownMenuItem(
                        value: 'Кето',
                        child: Text('Кето'),
                      ),
                      DropdownMenuItem(
                        value: 'Палео',
                        child: Text('Палео'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _dietType = value;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Аллергены',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  ...allergens.map((allergen) {
                    return CheckboxListTile(
                      title: Text(allergen),
                      value: _selectedAllergens.contains(allergen),
                      onChanged: (value) {
                        setState(() {
                          if (value == true) {
                            _selectedAllergens.add(allergen);
                          } else {
                            _selectedAllergens.remove(allergen);
                          }
                        });
                      },
                    );
                  }),
                  const SizedBox(height: 24),
                  Text(
                    'Настройки дневника',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _mealsPerDayController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Количество приёмов пищи в день',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final count = _parseInt(value ?? '');

                      if (count < 1 || count > 8) {
                        return 'Введите число от 1 до 8';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _waterGoalController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Цель по воде',
                      suffixText: 'мл',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final water = _parseInt(value ?? '');

                      if (water < 0 || water > 10000) {
                        return 'Введите значение от 0 до 10000 мл';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: isLoading ? null : _saveProfile,
                    icon: const Icon(Icons.check),
                    label: Text(isEditing ? 'Сохранить' : 'Создать профиль'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Заполните поле';
    }

    return null;
  }


  Future<void> _saveProfile() async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }

    final targetWeightText = _targetWeightController.text.trim();

    final profile = UserProfile(
      name: _nameController.text.trim(),
      gender: _gender,
      age: _parseInt(_ageController.text),
      height: _parseDouble(_heightController.text),
      weight: _parseDouble(_weightController.text),
      targetWeight: targetWeightText.isEmpty
          ? null
          : _parseDouble(targetWeightText),
      activityLevel: _activityLevel,
      goal: _goal,
      dietType: _dietType,
      allergens: List<String>.from(_selectedAllergens),
      mealsPerDay: _parseInt(_mealsPerDayController.text),
      waterGoalMl: _parseInt(_waterGoalController.text),
    );

    setState(() {
      _isSaving = true;
    });

    try {
      await context.read<ProfileCubit>().saveProfile(profile);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }


  double _parseDouble(String value) {
    return double.tryParse(value.replaceAll(',', '.')) ?? 0;
  }

  int _parseInt(String value) {
    return int.tryParse(value) ?? 0;
  }
}