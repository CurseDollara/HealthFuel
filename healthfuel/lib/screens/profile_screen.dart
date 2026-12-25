import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/user_profile.dart';
import 'profile_setup_screen.dart';
import '../widgets/weight_history_card.dart';
import '../widgets/hf_ui.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onSync});
  final VoidCallback? onSync;

  void _edit(BuildContext context, UserProfile profile) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSetupScreen(existingProfile: profile)));
  }

  Widget _metric(BuildContext context, String label, String value, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: HfColors.surface, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HfColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: HfColors.green),
        const SizedBox(height: 8),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19))),
      ]),
    ),
  );

  Widget _setting(BuildContext context, IconData icon, String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(children: [
      HfIconTile(icon, size: 38),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 3),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ])),
    ]),
  );

  String _ref(double? value) =>
      value == null ? 'Не рассчитано' : '${hfNumber(value)} г/сутки';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(builder: (context, state) {
      if (state is! ProfileLoaded) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final profile = state.profile;
      final name = profile.name.trim();
      final initial = name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
      return Scaffold(
        appBar: AppBar(title: const Text('Профиль'),
          actions: [
            if (onSync != null)
              IconButton(tooltip: 'Синхронизировать', icon: const Icon(Icons.sync_rounded), onPressed: onSync),
            IconButton(tooltip: 'Редактировать', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, profile)),
          ]),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 24), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: HfColors.green),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 31, backgroundColor: HfColors.greenLight,
                  child: Text(initial, style: const TextStyle(fontSize: 28, color: HfColors.green, fontWeight: FontWeight.w800))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(profile.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text('${profile.age} лет · ${profile.gender}', style: const TextStyle(color: Color(0xFFDCECE0), fontSize: 13)),
                ])),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.flag_outlined, color: Color(0xFFDCECE0), size: 19),
                const SizedBox(width: 8),
                Expanded(child: Text(profile.goal, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.directions_walk_outlined, color: Color(0xFFDCECE0), size: 19),
                const SizedBox(width: 8),
                Expanded(child: Text('Активность: ${profile.activityLevel.toLowerCase()}', style: const TextStyle(color: Color(0xFFE6F0E7)))),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            _metric(context, 'Вес', '${hfNumber(profile.weight)} кг', Icons.scale_outlined),
            const SizedBox(width: 8),
            _metric(context, 'Рост', '${hfNumber(profile.height, 0)} см', Icons.height_rounded),
          ]),
          if (profile.targetWeight != null) ...[
            const SizedBox(height: 9),
            Card(child: ListTile(
              leading: const HfIconTile(Icons.flag_outlined, size: 40),
              title: const Text('Целевой вес'),
              trailing: Text('${hfNumber(profile.targetWeight!)} кг', style: Theme.of(context).textTheme.titleMedium),
            )),
          ],
          const SizedBox(height: 16),
          const HfSection('Ориентиры'),
          Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _setting(context, Icons.local_fire_department_outlined, 'Оценка энергозатрат',
                profile.dailyCalories == null ? 'Не рассчитано' : '${hfNumber(profile.dailyCalories!, 0)} ккал/сутки'),
              const Divider(height: 1),
              _setting(context, Icons.egg_alt_outlined, 'Белки', _ref(profile.proteinEffectiveReference)),
              const Divider(height: 1),
              _setting(context, Icons.water_drop_outlined, 'Жиры', _ref(profile.fatEffectiveReference)),
              const Divider(height: 1),
              _setting(context, Icons.grass_rounded, 'Углеводы', _ref(profile.carbsEffectiveReference)),
            ]),
          )),
          const HfSection('Аллергены'),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: profile.allergens.isEmpty
            ? const Row(children: [Icon(Icons.health_and_safety_outlined, color: HfColors.muted), SizedBox(width: 8), Text('Не указаны')])
            : Wrap(spacing: 7, runSpacing: 7, children: [
              for (final item in profile.allergens)
                Chip(avatar: const Icon(Icons.warning_amber_rounded, size: 16), label: Text(item)),
            ]),
          )),
          WeightHistoryCard(history: profile.weightHistory),
          const SizedBox(height: 12),
          const HfSection('Аккаунт'),
          Card(child: Column(children: [
            ListTile(leading: const Icon(Icons.logout_rounded, color: HfColors.green),
              title: const Text('Выйти из аккаунта'), trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.read<AuthCubit>().logout()),
            const Divider(height: 1),
            ListTile(leading: const Icon(Icons.delete_outline_rounded, color: HfColors.red),
              title: const Text('Удалить аккаунт', style: TextStyle(color: HfColors.red)),
              onTap: () => _showDeleteAccountDialog(context)),
          ])),
        ]),
      );
    });
  }

  void _showDeleteAccountDialog(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Удалить аккаунт?'),
      content: const Text('Аккаунт, профиль и записи дневника будут удалены. Это действие нельзя отменить.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: HfColors.red),
          onPressed: () async {
            Navigator.pop(dialogContext);
            final error = await context.read<AuthCubit>().deleteAccount();
            if (context.mounted && error != null) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
            }
          },
          child: const Text('Удалить'),
        ),
      ],
    ),
  );
}
