import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/role_selection_screen.dart';
import 'screens/MainShell.dart';

void main() {
  runApp(const DamanahApp());
}

class DamanahApp extends StatelessWidget {
  const DamanahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Damanah',
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const SplashScreen(),
      routes: {
        '/role': (context) => const RoleSelectionScreen(),
        '/main': (context) => const MainShell(),
      },
    );
  }
}
