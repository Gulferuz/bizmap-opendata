import 'package:flutter/material.dart';
import 'core/app_colors.dart';
import 'screens/auth_screen.dart';

void main() {
  runApp(const BizMapApp());
}

class BizMapApp extends StatelessWidget {
  const BizMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BizMap — Аналитика и подбор локаций',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
      ),
      home: const AuthScreen(),
    );
  }
}