import 'package:flutter/material.dart';

/// HealthFuel's shared mobile palette. UI-only; no domain-specific calculations.
abstract final class HfColors {
  static const background = Color(0xFFF4F6F1);
  static const canvas = Color(0xFFE7EBE3);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF202D25);
  static const muted = Color(0xFF65726A);
  static const border = Color(0xFFE1E7DF);
  static const green = Color(0xFF285B43);
  static const greenLight = Color(0xFFE6F0E7);
  static const protein = Color(0xFF37658D);
  static const proteinLight = Color(0xFFE9F0F7);
  static const fat = Color(0xFF94601D);
  static const fatLight = Color(0xFFFFF1D9);
  static const carbs = Color(0xFF537044);
  static const carbsLight = Color(0xFFECF1E0);
  static const red = Color(0xFFAD4949);
}

ThemeData healthFuelTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: HfColors.green,
    brightness: Brightness.light,
  ).copyWith(
    primary: HfColors.green,
    onPrimary: Colors.white,
    primaryContainer: HfColors.greenLight,
    onPrimaryContainer: HfColors.green,
    surface: HfColors.surface,
    onSurface: HfColors.ink,
    onSurfaceVariant: HfColors.muted,
    outline: const Color(0xFFAEBBB0),
    outlineVariant: HfColors.border,
    error: HfColors.red,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  final radius = BorderRadius.circular(16);
  final inputBorder = OutlineInputBorder(
    borderRadius: radius,
    borderSide: const BorderSide(color: HfColors.border),
  );
  return base.copyWith(
    scaffoldBackgroundColor: HfColors.background,
    textTheme: base.textTheme.copyWith(
      headlineLarge: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: HfColors.ink),
      headlineMedium: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.7, color: HfColors.ink),
      headlineSmall: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.4, color: HfColors.ink),
      titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: HfColors.ink),
      titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HfColors.ink),
      titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: HfColors.ink),
      bodyLarge: const TextStyle(fontSize: 16, color: HfColors.ink, height: 1.35),
      bodyMedium: const TextStyle(fontSize: 14, color: HfColors.ink, height: 1.35),
      bodySmall: const TextStyle(fontSize: 12, color: HfColors.muted, height: 1.35),
      labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: HfColors.background,
      foregroundColor: HfColors.ink,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: HfColors.ink, letterSpacing: -.4),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: HfColors.surface, surfaceTintColor: Colors.transparent,
      elevation: 0, margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: HfColors.border)),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true, fillColor: HfColors.surface,
      border: inputBorder, enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: HfColors.green, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      prefixIconColor: HfColors.muted,
      suffixIconColor: HfColors.muted,
      labelStyle: const TextStyle(color: HfColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: HfColors.border),
        shape: RoundedRectangleBorder(borderRadius: radius),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      backgroundColor: HfColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: HfColors.greenLight,
      elevation: 0,
      height: 70,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: HfColors.surface, selectedColor: HfColors.greenLight,
      secondarySelectedColor: HfColors.greenLight,
      side: const BorderSide(color: HfColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      labelStyle: const TextStyle(color: HfColors.ink, fontSize: 13, fontWeight: FontWeight.w600),
    ),
    dividerTheme: base.dividerTheme.copyWith(color: HfColors.border, thickness: 1),
    snackBarTheme: base.snackBarTheme.copyWith(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: HfColors.ink,
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: HfColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: HfColors.surface, surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
      backgroundColor: HfColors.green, foregroundColor: Colors.white,
      elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

String hfNumber(num value, [int digits = 1]) {
  if (!value.isFinite) return '—';
  return value.toStringAsFixed(digits).replaceAll('.', ',');
}

String hfDate(String iso, {bool includeYear = false}) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  const months = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
  return '${parsed.day} ${months[parsed.month - 1]}${includeYear ? ' ${parsed.year}' : ''}';
}

IconData mealIcon(String meal) => switch (meal) {
  'Завтрак' => Icons.wb_sunny_outlined,
  'Обед' => Icons.lunch_dining_outlined,
  'Ужин' => Icons.nights_stay_outlined,
  'Перекус' => Icons.local_cafe_outlined,
  _ => Icons.restaurant_menu_rounded,
};

Color mealColor(String meal) => switch (meal) {
  'Завтрак' => HfColors.fat,
  'Обед' => HfColors.green,
  'Ужин' => HfColors.protein,
  _ => HfColors.carbs,
};

Color mealBackground(String meal) => switch (meal) {
  'Завтрак' => HfColors.fatLight,
  'Обед' => HfColors.greenLight,
  'Ужин' => HfColors.proteinLight,
  _ => HfColors.carbsLight,
};

class HfIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final double size;
  const HfIconTile(this.icon, {super.key, this.color = HfColors.green,
    this.background = HfColors.greenLight, this.size = 46});

  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * .31)),
    alignment: Alignment.center,
    child: Icon(icon, color: color, size: size * .5),
  );
}

class HfBrand extends StatelessWidget {
  const HfBrand({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => compact
    ? const Row(mainAxisSize: MainAxisSize.min, children: [
        HfIconTile(Icons.eco_rounded, size: 34),
        SizedBox(width: 8),
        Text('HealthFuel', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.6)),
      ])
    : Column(children: [
        Container(
          width: 78, height: 78,
          decoration: BoxDecoration(
            color: HfColors.green,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [BoxShadow(color: Color(0x26285B43), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 44),
        ),
        const SizedBox(height: 16),
        Text('HealthFuel', style: Theme.of(context).textTheme.headlineLarge),
      ]);
}

class HfSection extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final IconData? icon;
  const HfSection(this.title, {super.key, this.trailing, this.icon});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 4),
    child: Row(children: [
      if (icon != null) ...[
        Icon(icon, color: HfColors.green, size: 22),
        const SizedBox(width: 8),
      ],
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
      if (trailing != null) trailing!,
    ]),
  );
}

class HfEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const HfEmpty({super.key, required this.icon, required this.title, this.message, this.action});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      HfIconTile(icon, size: 64),
      const SizedBox(height: 14),
      Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
      if (message != null) ...[
        const SizedBox(height: 6),
        Text(message!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      ],
      if (action != null) ...[const SizedBox(height: 12), action!],
    ]),
  );
}

class HfMacroTiles extends StatelessWidget {
  const HfMacroTiles({super.key, required this.protein, required this.fat, required this.carbs,
    this.proteinReference, this.fatReference, this.carbsReference, this.showReferences = false});
  final double protein, fat, carbs;
  final double? proteinReference, fatReference, carbsReference;
  final bool showReferences;

  Widget _tile(BuildContext context, String label, IconData icon, double value,
      double? reference, Color color, Color background) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 6),
      Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text('${hfNumber(value)} г', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: HfColors.ink))),
      if (showReferences) ...[
        const SizedBox(height: 3),
        Text(reference != null ? 'Ориентир\n${hfNumber(reference)} г' : 'Нет ориентира',
          style: const TextStyle(fontSize: 11, color: HfColors.muted, height: 1.25)),
      ],
    ]),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final count = constraints.maxWidth >= 246 ? 3 : constraints.maxWidth >= 165 ? 2 : 1;
    final width = (constraints.maxWidth - (count - 1) * 8) / count;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      SizedBox(width: width, child: _tile(context, 'Белки', Icons.egg_alt_outlined, protein,
        proteinReference, HfColors.protein, HfColors.proteinLight)),
      SizedBox(width: width, child: _tile(context, 'Жиры', Icons.water_drop_outlined, fat,
        fatReference, HfColors.fat, HfColors.fatLight)),
      SizedBox(width: width, child: _tile(context, 'Углеводы', Icons.grass_rounded, carbs,
        carbsReference, HfColors.carbs, HfColors.carbsLight)),
    ]);
  });
}

class HfNutritionPanel extends StatelessWidget {
  const HfNutritionPanel({super.key, required this.title, required this.calories,
    required this.protein, required this.fat, required this.carbs, this.estimated = false});
  final String title;
  final double calories, protein, fat, carbs;
  final bool estimated;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Row(children: [
          const HfIconTile(Icons.local_fire_department_outlined,
            color: HfColors.fat, background: HfColors.fatLight, size: 42),
          const SizedBox(width: 10),
          Expanded(child: Text('${estimated ? '≈ ' : ''}${hfNumber(calories, 0)} ккал',
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 12),
        HfMacroTiles(protein: protein, fat: fat, carbs: carbs),
      ],
    )),
  );
}
