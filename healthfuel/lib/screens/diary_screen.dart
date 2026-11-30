import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../cubit/diary_state.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/diary_entry.dart';
import '../widgets/nutrition_card.dart';
import 'add_food_screen.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  static const List<String> mealTypes = [
    'Завтрак',
    'Обед',
    'Ужин',
    'Перекус',
  ];

  @override
  void initState() {
    super.initState();

    context.read<DiaryCubit>().loadDiary();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, profileState) {
        if (profileState is! ProfileLoaded) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final profile = profileState.profile;

        return BlocConsumer<DiaryCubit, DiaryState>(
          listener: (context, state) {
            if (state is DiaryFailure) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                ),
              );
            }
          },
          builder: (context, diaryState) {
            if (diaryState is DiaryInitial || diaryState is DiaryLoading) {
              return const Scaffold(
                appBar: _DiaryAppBar(),
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (diaryState is DiaryFailure) {
              return Scaffold(
                appBar: const _DiaryAppBar(),
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          diaryState.message,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () {
                            context.read<DiaryCubit>().loadDiary();
                          },
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            final loadedState = diaryState as DiaryLoaded;

            final dailyTarget = profile.dailyCalories;
            final consumed = loadedState.totalCalories;
            final remaining = dailyTarget - consumed;

            final progress = dailyTarget <= 0
                ? 0.0
                : (consumed / dailyTarget).clamp(0.0, 1.0).toDouble();

            return Scaffold(
              appBar: AppBar(
                title: const Text('Дневник питания'),
                actions: [
                  IconButton(
                    tooltip: 'Обновить',
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      context.read<DiaryCubit>().loadDiary();
                    },
                  ),
                  if (loadedState.entries.isNotEmpty)
                    IconButton(
                      tooltip: 'Очистить дневник',
                      icon: const Icon(Icons.delete_sweep),
                      onPressed: () {
                        _showClearDialog(context);
                      },
                    ),
                ],
              ),
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddFoodScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('Добавить'),
              ),
              body: RefreshIndicator(
                onRefresh: () {
                  return context.read<DiaryCubit>().loadDiary();
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Дата: ${loadedState.date}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    _buildCaloriesSummary(
                      context: context,
                      consumed: consumed,
                      dailyTarget: dailyTarget,
                      remaining: remaining,
                      progress: progress,
                    ),
                    const SizedBox(height: 12),
                    _buildMacrosSummary(loadedState),
                    const SizedBox(height: 16),
                    Text(
                      'Приёмы пищи',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    if (loadedState.entries.isEmpty)
                      _buildEmptyState(context)
                    else
                      ...mealTypes.map(
                            (mealType) => _buildMealSection(
                          context,
                          loadedState,
                          mealType,
                        ),
                      ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCaloriesSummary({
    required BuildContext context,
    required double consumed,
    required double dailyTarget,
    required double remaining,
    required double progress,
  }) {
    final isOverLimit = remaining < 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Сводка за сегодня',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress,
              minHeight: 12,
              borderRadius: BorderRadius.circular(20),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                NutritionCard(
                  title: 'Съедено',
                  value: consumed.round().toString(),
                  unit: 'ккал',
                  icon: Icons.restaurant,
                ),
                NutritionCard(
                  title: 'Норма',
                  value: dailyTarget.round().toString(),
                  unit: 'ккал',
                  icon: Icons.flag,
                ),
                NutritionCard(
                  title: isOverLimit ? 'Превышено' : 'Осталось',
                  value: remaining.abs().round().toString(),
                  unit: 'ккал',
                  icon: isOverLimit ? Icons.warning : Icons.check_circle,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacrosSummary(DiaryLoaded state) {
    return Row(
      children: [
        NutritionCard(
          title: 'Белки',
          value: state.totalProtein.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.fitness_center,
        ),
        NutritionCard(
          title: 'Жиры',
          value: state.totalFat.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.water_drop,
        ),
        NutritionCard(
          title: 'Углеводы',
          value: state.totalCarbs.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.grain,
        ),
      ],
    );
  }

  Widget _buildMealSection(
      BuildContext context,
      DiaryLoaded state,
      String mealType,
      ) {
    final entries = state.entries.where((entry) {
      return entry.mealType == mealType;
    }).toList();

    final mealCalories = entries.fold<double>(
      0,
          (sum, entry) => sum + entry.totalCalories,
    );

    return Card(
      child: ExpansionTile(
        initiallyExpanded: entries.isNotEmpty,
        title: Text(mealType),
        subtitle: Text('${mealCalories.round()} ккал'),
        children: [
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Нет добавленных продуктов'),
            )
          else
            ...entries.map((entry) {
              return _buildEntryTile(context, entry);
            }),
        ],
      ),
    );
  }

  Widget _buildEntryTile(
      BuildContext context,
      DiaryEntry entry,
      ) {
    return ListTile(
      title: Text(entry.productName),
      subtitle: Text(
        '${entry.amount.toStringAsFixed(0)} г • '
            '${entry.totalProtein.toStringAsFixed(1)} Б / '
            '${entry.totalFat.toStringAsFixed(1)} Ж / '
            '${entry.totalCarbs.toStringAsFixed(1)} У',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${entry.totalCalories.round()} ккал'),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              context.read<DiaryCubit>().deleteEntry(entry.id);
            },
          ),
        ],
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
              Icons.no_food,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'Дневник пока пуст',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Нажмите кнопку «Добавить», чтобы найти продукт в базе и внести его в дневник.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showClearDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Очистить дневник?'),
          content: const Text(
            'Все продукты, добавленные за текущий день, будут удалены из базы данных.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                context.read<DiaryCubit>().clearDiary();
                Navigator.pop(dialogContext);
              },
              child: const Text('Очистить'),
            ),
          ],
        );
      },
    );
  }
}

class _DiaryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _DiaryAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Дневник питания'),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}