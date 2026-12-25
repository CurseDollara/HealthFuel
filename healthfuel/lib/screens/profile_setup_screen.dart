import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/user_profile.dart';
import '../widgets/hf_ui.dart';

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
  final _proteinReferenceController = TextEditingController();
  final _fatReferenceController = TextEditingController();
  final _carbsReferenceController = TextEditingController();

  String _gender = 'Мужской';
  String _activityLevel = 'Умеренный';
  String _goal = 'Поддержание веса';

  final List<String> _selectedAllergens = [];

  static const allergens = [
    'Орехи',
    'Молоко',
    'Яйца',
    'Рыба',
    'Соя',
    'Глютен',
    'Арахис',
    'Кунжут',
    'Ракообразные',
    'Моллюски',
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

      _proteinReferenceController.text = profile.proteinReference?.toString() ?? '';
      _fatReferenceController.text = profile.fatReference?.toString() ?? '';
      _carbsReferenceController.text = profile.carbsReference?.toString() ?? '';

      _gender = profile.gender;
      _activityLevel = profile.activityLevel;
      _goal = profile.goal;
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
    _proteinReferenceController.dispose();
    _fatReferenceController.dispose();
    _carbsReferenceController.dispose();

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
          title: Text(isEditing ? 'Настройки профиля' : 'Создать профиль'),
        ),
        body: BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, state) {
            final isLoading = state is ProfileLoading || _isSaving;

            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const HfSection('Основные данные', icon: Icons.person_outline_rounded),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Имя пользователя',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: _requiredValidator,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _gender,
                    decoration: const InputDecoration(
                      labelText: 'Пол',
                      prefixIcon: Icon(Icons.wc_outlined),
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
                    onChanged: (_) => setState(() {}),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Возраст',
                      prefixIcon: Icon(Icons.cake_outlined),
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
                      prefixIcon: Icon(Icons.height_rounded),
                      suffixText: 'см',
                    ),
                    validator: (value) {
                      final height = _parseDouble(value ?? '');

                      if (!height.isFinite || height < 100 || height > 250) {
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
                      prefixIcon: Icon(Icons.scale_outlined),
                      suffixText: 'кг',
                    ),
                    validator: (value) {
                      final weight = _parseDouble(value ?? '');

                      if (!weight.isFinite || weight < 30 || weight > 300) {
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
                      prefixIcon: Icon(Icons.flag_outlined),
                      suffixText: 'кг',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return null;
                      final weight = _parseDouble(value);
                      return weight.isFinite && weight >= 30 && weight <= 300 ? null : 'Проверьте значение веса';
                    },
                  ),
                  const SizedBox(height: 24),
                  const HfSection('Цель и активность', icon: Icons.directions_walk_outlined),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _activityLevel,
                    decoration: const InputDecoration(
                      labelText: 'Уровень активности',
                      prefixIcon: Icon(Icons.directions_walk_outlined),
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
                      prefixIcon: Icon(Icons.flag_outlined),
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
                  const SizedBox(height: 24),
                  const HfSection('Аллергены', icon: Icons.health_and_safety_outlined),
                  Text('Отметьте аллергены для предупреждений в каталоге.',
                    style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 7, children: [
                    for (final allergen in allergens)
                      FilterChip(
                        label: Text(allergen),
                        selected: _selectedAllergens.contains(allergen),
                        onSelected: (value) => setState(() {
                          if (value) {
                            if (!_selectedAllergens.contains(allergen)) _selectedAllergens.add(allergen);
                          } else {
                            _selectedAllergens.remove(allergen);
                          }
                        }),
                      ),
                  ]),
                  const SizedBox(height: 18),
                  if (_parseInt(_ageController.text) >= 18)
                    Card(child: ExpansionTile(
                      maintainState: true,
                      leading: const Icon(Icons.tune_rounded, color: HfColors.green),
                      title: const Text('Ориентиры БЖУ'),
                      subtitle: const Text('Автоматический расчёт или ручная настройка'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        const Text('Пустое поле — автоматический расчёт.'),
                        const SizedBox(height: 10),
                        _referenceField('Ориентир белков', _proteinReferenceController),
                        const SizedBox(height: 12),
                        _referenceField('Ориентир жиров', _fatReferenceController),
                        const SizedBox(height: 12),
                        _referenceField('Ориентир углеводов', _carbsReferenceController),
                      ],
                    )),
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

  double? _optionalDouble(String value) =>
      _parseInt(_ageController.text) < 18 || value.trim().isEmpty
          ? null : double.tryParse(value.replaceAll(',', '.'));

  Widget _referenceField(String title, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: title,
        suffixText: 'г/день',
        hintText: 'Автоматически',
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return null;
        final parsed = double.tryParse(value.replaceAll(',', '.'));
        if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 10000) {
          return 'Укажите положительное число или оставьте поле пустым';
        }
        return null;
      },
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
      allergens: List<String>.from(_selectedAllergens),
      proteinReference: _optionalDouble(_proteinReferenceController.text),
      fatReference: _optionalDouble(_fatReferenceController.text),
      carbsReference: _optionalDouble(_carbsReferenceController.text),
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
