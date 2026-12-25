import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import 'hf_ui.dart';

class DailyNutritionCard extends StatelessWidget {
  const DailyNutritionCard({super.key, required this.profile, required this.calories,
    required this.protein, required this.fat, required this.carbs, this.detailed = false});
  final UserProfile profile;
  final double calories, protein, fat, carbs;
  final bool detailed;

  Widget _comparison(BuildContext context, String label, double value,
      double? reference, String unit, IconData icon, Color color) {
    final digits = unit == 'г' ? 1 : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 21),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 3),
          Text('Учтено ${hfNumber(value, digits)} $unit', style: Theme.of(context).textTheme.bodySmall),
          if (reference != null && reference > 0) ...[
            Text('Ориентир ${hfNumber(reference, digits)} $unit', style: Theme.of(context).textTheme.bodySmall),
            Text('Разница ${hfNumber(value - reference, digits)} $unit', style: Theme.of(context).textTheme.bodySmall),
          ],
        ])),
        if (reference != null && reference > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(color: HfColors.background, borderRadius: BorderRadius.circular(10)),
            child: Text('${hfNumber(100 * value / reference, 0)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF234C38), Color(0xFF33745A)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.local_fire_department_outlined, color: Color(0xFFC9DDCC), size: 22),
          const SizedBox(width: 8),
          const Expanded(child: Text('Учтено за день', style: TextStyle(color: Color(0xFFE3F0E5), fontSize: 14, fontWeight: FontWeight.w600))),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0x28FFFFFF), borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.restaurant_rounded, color: Colors.white, size: 19),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 7, children: [
          Text(hfNumber(calories, 0), style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -1.4)),
          const Text('ккал', style: TextStyle(color: Color(0xFFC9DDCC), fontSize: 16)),
        ]),
        const SizedBox(height: 9),
        Text(profile.dailyCalories == null
          ? 'По внесённым записям'
          : 'Оценка энергозатрат: ${hfNumber(profile.dailyCalories!, 0)} ккал/сутки',
          style: const TextStyle(color: Color(0xFFDCECE0), fontSize: 12)),
      ]),
    ),
    const SizedBox(height: 10),
    HfMacroTiles(protein: protein, fat: fat, carbs: carbs, showReferences: true,
      proteinReference: profile.proteinEffectiveReference,
      fatReference: profile.fatEffectiveReference, carbsReference: profile.carbsEffectiveReference),
    if (detailed) ...[
      const SizedBox(height: 14),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const HfSection('Сравнение с ориентирами'),
          _comparison(context, 'Энергия', calories, profile.dailyCalories, 'ккал', Icons.local_fire_department_outlined, HfColors.green),
          const Divider(height: 1),
          _comparison(context, 'Белки', protein, profile.proteinEffectiveReference, 'г', Icons.egg_alt_outlined, HfColors.protein),
          const Divider(height: 1),
          _comparison(context, 'Жиры', fat, profile.fatEffectiveReference, 'г', Icons.water_drop_outlined, HfColors.fat),
          const Divider(height: 1),
          _comparison(context, 'Углеводы', carbs, profile.carbsEffectiveReference, 'г', Icons.grass_rounded, HfColors.carbs),
        ],
      ))),
    ],
    Padding(padding: const EdgeInsets.only(top: 8, bottom: 3), child: Text(
      'По записям дневника; ориентиры и КБЖУ рецептов приблизительны.',
      style: Theme.of(context).textTheme.bodySmall,
    )),
  ]);
}
