import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../cubit/diary_state.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/diary_entry.dart';
import '../widgets/daily_nutrition_card.dart';
import '../widgets/hf_ui.dart';
import 'add_food_screen.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  static const mealTypes = ['Завтрак', 'Обед', 'Ужин', 'Перекус'];

  @override
  void initState() {
    super.initState();
    context.read<DiaryCubit>().loadDiary();
  }

  String _iso(DateTime day) => day.toIso8601String().substring(0, 10);

  void _move(int days) {
    final cubit = context.read<DiaryCubit>();
    final current = DateTime.parse(cubit.currentDate);
    final target = DateTime(current.year, current.month, current.day + days);
    if (_iso(target).compareTo(_iso(DateTime.now())) <= 0) {
      cubit.loadDiary(date: _iso(target));
    }
  }

  Future<void> _pickDate() async {
    final cubit = context.read<DiaryCubit>();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(cubit.currentDate),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Выберите дату дневника',
      cancelText: 'Отмена',
      confirmText: 'Выбрать',
    );
    if (selected != null && mounted) await cubit.loadDiary(date: _iso(selected));
  }

  Future<void> _openAddMenu([String? meal]) async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => AddFoodScreen(initialMealType: meal),
    ));
  }

  Future<void> _edit(DiaryEntry entry) async {
    final form = GlobalKey<FormState>();
    String amountText = entry.amount.toString();
    var meal = entry.mealType;
    final isPortion = entry.unit == 'portion';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(entry.productName),
          content: SingleChildScrollView(child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: meal,
                  decoration: const InputDecoration(labelText: 'Приём пищи'),
                  items: mealTypes.map((name) =>
                      DropdownMenuItem(value: name, child: Text(name))).toList(),
                  onChanged: (value) { if (value != null) setDialogState(() => meal = value); },
                ),
                if (!isPortion)
                  TextFormField(
                    initialValue: amountText,
                    onChanged: (value) => amountText = value,
                    decoration: const InputDecoration(labelText: 'Количество, г'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) {
                      final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                      return parsed != null && parsed.isFinite && parsed > 0 && parsed <= 10000
                          ? null : 'Проверьте количество';
                    },
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Количество порциями (старая запись)'),
                  ),
              ],
            ),
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
            FilledButton(onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialogContext, true);
            }, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
    final parsed = double.tryParse(amountText.replaceAll(',', '.'));
    if (saved == true && mounted) {
      await context.read<DiaryCubit>().updateEntry(
        entryId: entry.id, mealType: meal, amount: isPortion ? null : parsed,
      );
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистить выбранный день?'),
        content: const Text('Все записи за выбранную дату будут удалены.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Очистить')),
        ],
      ),
    );
    if (confirmed == true && mounted) await context.read<DiaryCubit>().clearDiary();
  }

  Widget _meal(DiaryLoaded day, String meal) {
    final entries = day.entries.where((e) => e.mealType == meal).toList();
    final calories = entries.fold<double>(0, (v, e) => v + e.totalCalories);
    return Card(child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          HfIconTile(mealIcon(meal), color: mealColor(meal), background: mealBackground(meal)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meal, style: Theme.of(context).textTheme.titleMedium),
            Text(entries.isEmpty ? 'Нет записей' : '${entries.length} зап. · ${hfNumber(calories, 0)} ккал',
              style: Theme.of(context).textTheme.bodySmall),
          ])),
          IconButton(
            tooltip: 'Добавить · $meal', icon: const Icon(Icons.add_circle_outline_rounded, color: HfColors.green, size: 28),
            onPressed: () => _openAddMenu(meal),
          ),
        ]),
        if (entries.isNotEmpty) ...[
          const SizedBox(height: 9),
          for (final entry in entries) ...[
            const Divider(height: 1),
            Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _edit(entry),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(entry.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 3),
                      Text('${entry.unit == "portion" ? "${hfNumber(entry.amount)} порц." : "${hfNumber(entry.amount)} г"} · ${entry.nutritionEstimated ? "≈ " : ""}${hfNumber(entry.totalCalories, 0)} ккал',
                        style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Wrap(spacing: 9, children: [
                        Text('Б ${hfNumber(entry.totalProtein)}', style: const TextStyle(color: HfColors.protein, fontSize: 12)),
                        Text('Ж ${hfNumber(entry.totalFat)}', style: const TextStyle(color: HfColors.fat, fontSize: 12)),
                        Text('У ${hfNumber(entry.totalCarbs)} г', style: const TextStyle(color: HfColors.carbs, fontSize: 12)),
                      ]),
                    ]),
                  ),
                )),
                PopupMenuButton<String>(
                  tooltip: 'Действия с записью',
                  onSelected: (action) {
                    if (action == 'edit') {_edit(entry);}
                    else {context.read<DiaryCubit>().deleteEntry(entry.id);}
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Редактировать')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
              ],
            )),
          ],
        ],
      ]),
    ));
  }

  Widget _dateBar(String selected, String today) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
    child: Card(margin: EdgeInsets.zero, child: Row(children: [
      IconButton(onPressed: () => _move(-1), tooltip: 'Предыдущий день', icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(child: InkWell(
        borderRadius: BorderRadius.circular(16), onTap: _pickDate,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.calendar_today_outlined, size: 15, color: HfColors.green),
            const SizedBox(width: 6),
            Flexible(child: Text(selected == today ? 'Сегодня' : hfDate(selected),
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
          ]),
          if (selected == today) Text(hfDate(selected), style: Theme.of(context).textTheme.bodySmall),
          if (selected != today) Text('Выбрать дату', style: Theme.of(context).textTheme.bodySmall),
        ])),
      )),
      IconButton(onPressed: selected == today ? null : () => _move(1), tooltip: 'Следующий день', icon: const Icon(Icons.chevron_right_rounded)),
    ])),
  );
  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileCubit>().state;
    if (profileState is! ProfileLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return BlocBuilder<DiaryCubit, DiaryState>(
      builder: (context, state) {
        final cubit = context.read<DiaryCubit>();
        final selected = cubit.currentDate;
        final today = _iso(DateTime.now());
        return Scaffold(
          appBar: AppBar(
            title: const HfBrand(compact: true),
            actions: [
              IconButton(tooltip: 'Обновить', onPressed: () => cubit.loadDiary(), icon: const Icon(Icons.refresh_rounded)),
              if (state is DiaryLoaded && state.entries.isNotEmpty)
                IconButton(tooltip: 'Очистить выбранный день', onPressed: _clear, icon: const Icon(Icons.delete_sweep)),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: state is DiaryLoaded ? () => _openAddMenu() : null,
            icon: const Icon(Icons.add), label: const Text('Добавить'),
          ),
          body: Column(
            children: [
              _dateBar(selected, today),
              if (selected != today)
                TextButton.icon(onPressed: () => cubit.loadDiary(date: today),
                  icon: const Icon(Icons.today_outlined, size: 18), label: const Text('К сегодняшнему дню')),
              Expanded(
                child: state is DiaryLoaded
                    ? RefreshIndicator(
                        onRefresh: () => cubit.loadDiary(),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          children: [
                            HfSection('Дневник питания'),
                            DailyNutritionCard(
                              profile: profileState.profile, calories: state.totalCalories,
                              protein: state.totalProtein, fat: state.totalFat, carbs: state.totalCarbs,
                            ),
                            const SizedBox(height: 12),
                            const HfSection('Приёмы пищи'),
                            for (final meal in mealTypes) _meal(state, meal),
                            const SizedBox(height: 80),
                          ],
                        ),
                      )
                    : state is DiaryFailure
                      ? Center(child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(state.message),
                            FilledButton(onPressed: () => cubit.loadDiary(), child: const Text('Повторить')),
                          ]),
                        ))
                      : const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        );
      },
    );
  }
}
