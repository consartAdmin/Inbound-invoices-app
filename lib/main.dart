import 'dart:async';

import 'package:flutter/material.dart';

import 'access_gate.dart';
import 'access_service.dart';

import 'api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.instance.load();
  await AccessService.instance.load();
  watchAccess();
  // Confere a chave na Consart sem segurar a abertura.
  unawaited(AccessService.instance.recheck());
  runApp(const EntradasApp());
}

class EntradasApp extends StatelessWidget {
  const EntradasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0E7C66));
    return MaterialApp(
      navigatorKey: accessNavigator,
      title: 'CONSART Entradas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0E7C66),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
      home: startPage(),
    );
  }
}
