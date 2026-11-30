import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../cubit/diary_state.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../widgets/nutrition_card.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  @override
  void initState() {
    super.initState();

    final diaryState = context.read<DiaryCubit>().state;

    if (diaryState is DiaryInitial) {
      context.read<DiaryCubit>().loadDiary();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, profileState) {
        if (profileState is! ProfileLoaded) {
          return const Scaffold(
            appBar: _AnalyticsAppBar(),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final profile = profileState.profile;

        return BlocBuilder<DiaryCubit, DiaryState>(
          builder: (context, diaryState) {
            if (diaryState is DiaryInitial || diaryState is DiaryLoading) {
              return const Scaffold(
                appBar: _AnalyticsAppBar(),
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (diaryState is DiaryFailure) {
              return Scaffold(
                appBar: const _AnalyticsAppBar(),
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

            final loadedDiary = diaryState as DiaryLoaded;

            final dailyTarget = profile.dailyCalories;
            final consumed = loadedDiary.totalCalories;
            final remaining = dailyTarget - consumed;

            final progress = dailyTarget <= 0
                ? 0.0
                : (consumed / dailyTarget).clamp(0.0, 1.0).toDouble();

            final percent = dailyTarget <= 0
                ? 0
                : ((consumed / dailyTarget) * 100).round();

            final statusText = _getStatusText(
              consumed: consumed,
              dailyTarget: dailyTarget,
            );

            final statusIcon = _getStatusIcon(
              consumed: consumed,
              dailyTarget: dailyTarget,
            );

            return Scaffold(
              appBar: AppBar(
                title: const Text('Аналитика'),
                actions: [
                  IconButton(
                    tooltip: 'Обновить',
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      context.read<DiaryCubit>().loadDiary();
                    },
                  ),
                ],
              ),
              body: RefreshIndicator(
                onRefresh: () {
                  return context.read<DiaryCubit>().loadDiary();
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Сводка за ${loadedDiary.date}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    _buildProgressCard(
                      context: context,
                      progress: progress,
                      percent: percent,
                      statusText: statusText,
                      statusIcon: statusIcon,
                      consumed: consumed,
                      dailyTarget: dailyTarget,
                      remaining: remaining,
                    ),
                    const SizedBox(height: 12),
                    _buildCaloriesCards(
                      consumed: consumed,
                      dailyTarget: dailyTarget,
                      remaining: remaining,
                    ),
                    const SizedBox(height: 12),
                    _buildMacrosCards(loadedDiary),
                    const SizedBox(height: 12),
                    _buildDiaryStatsCard(context, loadedDiary),
                    const SizedBox(height: 12),
                    _buildRecommendationCard(
                      context: context,
                      consumed: consumed,
                      dailyTarget: dailyTarget,
                      remaining: remaining,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProgressCard({
    required BuildContext context,
    required double progress,
    required int percent,
    required String statusText,
    required IconData statusIcon,
    required double consumed,
    required double dailyTarget,
    required double remaining,
  }) {
    final isOverLimit = remaining < 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(
              statusIcon,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              statusText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              minHeight: 14,
              borderRadius: BorderRadius.circular(20),
            ),
            const SizedBox(height: 12),
            Text(
              '$percent% от дневной нормы',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              isOverLimit
                  ? 'Превышение: ${remaining.abs().round()} ккал'
                  : 'Осталось: ${remaining.round()} ккал',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaloriesCards({
    required double consumed,
    required double dailyTarget,
    required double remaining,
  }) {
    final isOverLimit = remaining < 0;

    return Row(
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
    );
  }

  Widget _buildMacrosCards(DiaryLoaded diary) {
    return Row(
      children: [
        NutritionCard(
          title: 'Белки',
          value: diary.totalProtein.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.fitness_center,
        ),
        NutritionCard(
          title: 'Жиры',
          value: diary.totalFat.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.water_drop,
        ),
        NutritionCard(
          title: 'Углеводы',
          value: diary.totalCarbs.toStringAsFixed(1),
          unit: 'г',
          icon: Icons.grain,
        ),
      ],
    );
  }

  Widget _buildDiaryStatsCard(
      BuildContext context,
      DiaryLoaded diary,
      ) {
    final breakfastCount = _countByMealType(diary, 'Завтрак');
    final lunchCount = _countByMealType(diary, 'Обед');
    final dinnerCount = _countByMealType(diary, 'Ужин');
    final snackCount = _countByMealType(diary, 'Перекус');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Статистика дневника',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              'Всего записей',
              diary.entries.length.toString(),
            ),
            _buildInfoRow(
              'Завтрак',
              breakfastCount.toString(),
            ),
            _buildInfoRow(
              'Обед',
              lunchCount.toString(),
            ),
            _buildInfoRow(
              'Ужин',
              dinnerCount.toString(),
            ),
            _buildInfoRow(
              'Перекус',
              snackCount.toString(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendationCard({
    required BuildContext context,
    required double consumed,
    required double dailyTarget,
    required double remaining,
  }) {
    final recommendation = _getRecommendation(
      consumed: consumed,
      dailyTarget: dailyTarget,
      remaining: remaining,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.tips_and_updates),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                recommendation,
                style: Theme.of(context).textTheme.bodyLarge,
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

  int _countByMealType(DiaryLoaded diary, String mealType) {
    return diary.entries.where((entry) => entry.mealType == mealType).length;
  }

  String _getStatusText({
    required double consumed,
    required double dailyTarget,
  }) {
    if (dailyTarget <= 0) {
      return 'Норма калорий не рассчитана';
    }

    final ratio = consumed / dailyTarget;

    if (ratio < 0.75) {
      return 'Пока есть заметный недобор';
    }

    if (ratio <= 1.05) {
      return 'Рацион близок к дневной норме';
    }

    return 'Дневная норма превышена';
  }

  IconData _getStatusIcon({
    required double consumed,
    required double dailyTarget,
  }) {
    if (dailyTarget <= 0) {
      return Icons.info;
    }

    final ratio = consumed / dailyTarget;

    if (ratio < 0.75) {
      return Icons.timelapse;
    }

    if (ratio <= 1.05) {
      return Icons.check_circle;
    }

    return Icons.warning;
  }

  String _getRecommendation({
    required double consumed,
    required double dailyTarget,
    required double remaining,
  }) {
    if (dailyTarget <= 0) {
      return 'Заполните профиль, чтобы приложение могло рассчитать дневную норму калорий.';
    }

    final ratio = consumed / dailyTarget;

    if (ratio < 0.5) {
      return 'Сегодня внесено мало данных. Добавьте остальные приёмы пищи, чтобы аналитика была точнее.';
    }

    if (ratio < 0.75) {
      return 'До дневной нормы ещё далеко. Можно добавить полноценный приём пищи или полезный перекус.';
    }

    if (ratio <= 1.05) {
      return 'Потребление калорий находится близко к цели. Продолжайте придерживаться выбранного плана.';
    }

    return 'Дневная норма превышена. В следующий приём пищи лучше выбрать более лёгкий продукт.';
  }
}

class _AnalyticsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _AnalyticsAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Аналитика'),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}