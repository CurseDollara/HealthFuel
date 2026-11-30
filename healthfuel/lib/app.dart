import 'package:flutter/material.dart';

import 'screens/auth_gate.dart';

class HealthFuelApp extends StatelessWidget {
  const HealthFuelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HealthFuel',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}