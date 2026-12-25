import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:math' as math;

import 'screens/auth_gate.dart';
import 'widgets/hf_ui.dart';

class HealthFuelApp extends StatelessWidget {
  const HealthFuelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HealthFuel',
      debugShowCheckedModeBanner: false,
      theme: healthFuelTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => LayoutBuilder(builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 540.0);
        // Keep the entire route area (including dialogs) phone-width on desktop.
        return ColoredBox(
          color: HfColors.canvas,
          child: Center(
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(size: Size(width, constraints.maxHeight)),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      }),
      home: const AuthGate(),
    );
  }
}
