import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/diary_cubit.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../repositories/diary_repository.dart';
import '../models/user_profile.dart';
import '../widgets/daily_nutrition_card.dart';
import '../widgets/hf_ui.dart';
import 'profile_setup_screen.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  static const labels = {'calories': 'Энергия', 'protein': 'Белки', 'fat': 'Жиры', 'carbs': 'Углеводы'};
  static const icons = {
    'calories': Icons.local_fire_department_outlined,
    'protein': Icons.egg_alt_outlined, 'fat': Icons.water_drop_outlined, 'carbs': Icons.grass_rounded,
  };
  static const colors = {
    'calories': HfColors.green, 'protein': HfColors.protein, 'fat': HfColors.fat, 'carbs': HfColors.carbs,
  };
  late String _end;
  int _days = 1;
  String _metric = 'calories';
  String? _selectedDate;
  late Future<DiaryPeriodResult> _future;

  @override
  void initState() {
    super.initState();
    _end = context.read<DiaryCubit>().currentDate;
    _future = _request();
  }

  Future<DiaryPeriodResult> _request() => context.read<DiaryRepository>().getSummary(endDate: _end, days: _days);
  void _reload() => setState(() { _selectedDate = null; _future = _request(); });

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_end), firstDate: DateTime(2000), lastDate: DateTime.now(),
      helpText: 'Конец периода', confirmText: 'Выбрать', cancelText: 'Отмена',
    );
    if (date != null && mounted) setState(() {
      _end = date.toIso8601String().substring(0, 10);
      _selectedDate = null;
      _future = _request();
    });
  }

  String _unit(String key) => key == 'calories' ? 'ккал' : 'г';
  String _number(String key, double? value) => value == null ? '—' : hfNumber(value, key == 'calories' ? 0 : 1);
  double? _reference(UserProfile profile, String key) => switch (key) {
    'calories' => profile.dailyCalories, 'protein' => profile.proteinEffectiveReference,
    'fat' => profile.fatEffectiveReference, 'carbs' => profile.carbsEffectiveReference,
    _ => null,
  };

  Widget _periodTotals(DiaryPeriodResult result, UserProfile profile) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const HfSection('Итоги периода', icon: Icons.insights_rounded),
        for (final key in labels.keys) ...[
          if (key != 'calories') const Divider(height: 1),
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              HfIconTile(icons[key]!, size: 38, color: colors[key]!, background: HfColors.background),
              const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(labels[key]!, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text('Всего: ${_number(key, result.totals[key])} ${_unit(key)}'),
                Text('Среднее: ${_number(key, result.averages[key])} ${_unit(key)}',
                  style: Theme.of(context).textTheme.bodySmall),
                if (result.averages[key] != null && (_reference(profile, key) ?? 0) > 0) ...[
                  Text('Ориентир: ${_number(key, _reference(profile, key))} ${_unit(key)}',
                    style: Theme.of(context).textTheme.bodySmall),
                  Text('Разница: ${_number(key, result.averages[key]! - _reference(profile, key)!)} ${_unit(key)}',
                    style: Theme.of(context).textTheme.bodySmall),
                ],
              ])),
              if (result.averages[key] != null && (_reference(profile, key) ?? 0) > 0)
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(color: HfColors.background, borderRadius: BorderRadius.circular(9)),
                  child: Text('${hfNumber(100 * result.averages[key]! / _reference(profile, key)!, 0)}%',
                    style: TextStyle(color: colors[key], fontWeight: FontWeight.w700))),
            ],
          )),
        ],
        const SizedBox(height: 5),
        Text('Среднее — по дням с записями. Ориентиры текущие; КБЖУ рецептов приблизительны.',
          style: Theme.of(context).textTheme.bodySmall),
      ],
    )),
  );

  Widget _chart(DiaryPeriodResult result) {
    final maximum = result.days.fold<double>(0, (m, day) => math.max(m, day.values[_metric] ?? 0).toDouble());
    final color = colors[_metric]!;
    DiaryDayTotals? selected;
    for (final day in result.days) {
      if (day.date == _selectedDate) selected = day;
    }
    final shown = selected ?? (result.days.isEmpty ? null : result.days.last);
    return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const HfSection('По дням', icon: Icons.bar_chart_rounded),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final entry in labels.entries) ...[
            ChoiceChip(label: Text(entry.value), selected: entry.key == _metric,
              onSelected: (_) => setState(() => _metric = entry.key)),
            const SizedBox(width: 6),
          ],
        ])),
        const SizedBox(height: 15),
        if (result.loggedDays == 0)
          const HfEmpty(icon: Icons.bar_chart_outlined, title: 'Нет записей за период')
        else LayoutBuilder(builder: (context, constraints) {
          final width = math.max(constraints.maxWidth, result.days.length * 38.0);
          final col = width / math.max(result.days.length, 1);
          return SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(
            width: width,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final day in result.days)
                SizedBox(width: col, child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _selectedDate = day.date),
                  child: Tooltip(
                    message: '${hfDate(day.date)}: ${day.entryCount == 0 ? 'нет записей' : '${_number(_metric, day.values[_metric])} ${_unit(_metric)}'}',
                    child: Column(children: [
                      SizedBox(height: 114, child: Align(alignment: Alignment.bottomCenter,
                        child: Container(
                          width: math.min(22.0, col * .55),
                          height: day.entryCount == 0 ? 5 : maximum <= 0 ? 5
                              : math.max(5.0, 114 * (day.values[_metric] ?? 0) / maximum),
                          decoration: BoxDecoration(
                            color: day.entryCount == 0 ? HfColors.border
                              : day.date == shown?.date ? color : color.withValues(alpha: .56),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      )),
                      const SizedBox(height: 7),
                      Text(day.date.substring(8), style: TextStyle(
                        color: day.date == shown?.date ? color : HfColors.muted,
                        fontSize: 11, fontWeight: day.date == shown?.date ? FontWeight.w700 : FontWeight.w400,
                      )),
                    ]),
                  ),
                )),
            ]),
          ));
        }),
        if (shown != null && result.loggedDays > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: HfColors.background, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Expanded(child: Text(hfDate(shown.date), style: Theme.of(context).textTheme.titleSmall)),
              Flexible(child: Text(
                shown.entryCount == 0 ? 'Нет записей' : '${_number(_metric, shown.values[_metric])} ${_unit(_metric)}',
                textAlign: TextAlign.end, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
            ]),
          ),
          const SizedBox(height: 6),
          Text('Высота столбцов — относительно максимума за период. Нажмите на дату.',
            style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    )));
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileCubit>().state;
    if (profileState is! ProfileLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final profile = profileState.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Аналитика'),
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh_rounded), tooltip: 'Обновить')]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 22), children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('День')),
            ButtonSegment(value: 7, label: Text('7 дней')),
            ButtonSegment(value: 30, label: Text('30 дней')),
          ],
          selected: {_days}, showSelectedIcon: false,
          onSelectionChanged: (value) => setState(() {
            _days = value.first; _selectedDate = null; _future = _request();
          }),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(icon: const Icon(Icons.calendar_today_outlined),
          onPressed: _selectDate, label: Text(_days == 1 ? hfDate(_end, includeYear: true) : 'До ${hfDate(_end, includeYear: true)}')),
        const SizedBox(height: 14),
        FutureBuilder<DiaryPeriodResult>(future: _future, builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.hasError || !snapshot.hasData) return HfEmpty(
            icon: Icons.cloud_off_outlined, title: 'Не удалось получить статистику',
            message: '${snapshot.error ?? ""}', action: FilledButton(onPressed: _reload, child: const Text('Повторить')));
          final result = snapshot.data!;
          if (_days == 1) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (result.loggedDays == 0) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('За выбранную дату нет записей.')),
            DailyNutritionCard(profile: profile, calories: result.totals['calories']!, protein: result.totals['protein']!,
              fat: result.totals['fat']!, carbs: result.totals['carbs']!, detailed: true),
            if (profile.age >= 18) OutlinedButton.icon(icon: const Icon(Icons.tune_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSetupScreen(existingProfile: profile))),
              label: const Text('Настроить ориентиры')),
          ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(
              color: HfColors.green, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                const Icon(Icons.calendar_month_rounded, color: Color(0xFFDCECE0), size: 30),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${hfDate(result.start)} — ${hfDate(result.end)}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  Text('Дней с записями: ${result.loggedDays} из ${result.days.length}', style: const TextStyle(color: Color(0xFFDCECE0))),
                ])),
              ]),
            ),
            const SizedBox(height: 12),
            _chart(result),
            _periodTotals(result, profile),
          ]);
        }),
      ]),
    );
  }
}
