import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import 'profile_setup_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state is! ProfileLoaded) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final profile = state.profile;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Профиль'),
            actions: [
              IconButton(
                tooltip: 'Редактировать профиль',
                icon: const Icon(Icons.edit),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileSetupScreen(
                        existingProfile: profile,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(
              children: [
                Text(
                  profile.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    title: const Text('Цель'),
                    subtitle: Text(profile.goal),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Тип питания'),
                    subtitle: Text(profile.dietType),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Аллергены'),
                    subtitle: Text(
                      profile.allergens.isEmpty
                          ? 'Не указаны'
                          : profile.allergens.join(', '),
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Вес'),
                    subtitle: Text('${profile.weight} кг'),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Целевой вес'),
                    subtitle: Text(
                      profile.targetWeight == null
                          ? 'Не указан'
                          : '${profile.targetWeight} кг',
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Рост'),
                    subtitle: Text('${profile.height} см'),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Уровень активности'),
                    subtitle: Text(profile.activityLevel),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Дневная норма калорий'),
                    subtitle: Text('${profile.dailyCalories.round()} ккал'),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Цель по воде'),
                    subtitle: Text('${profile.waterGoalMl} мл'),
                  ),
                ),
                Card(
                  child: ListTile(
                    title: const Text('Приёмов пищи в день'),
                    subtitle: Text('${profile.mealsPerDay}'),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () {
                    context.read<AuthCubit>().logout();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Выйти из аккаунта'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    _showDeleteAccountDialog(context);
                  },
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Удалить аккаунт'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Удалить аккаунт?'),
          content: const Text(
            'Аккаунт, профиль и записи дневника будут удалены из базы данных. Это действие нельзя отменить.',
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
                Navigator.pop(dialogContext);
                context.read<AuthCubit>().deleteAccount();
              },
              child: const Text('Удалить'),
            ),
          ],
        );
      },
    );
  }
}