import 'package:flutter/material.dart';

import '../features/simulator/presentation/pages/simulator_page.dart';
import 'theme/app_theme.dart';

class RubikApp extends StatelessWidget {
  const RubikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rubik Studio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const SimulatorPage(),
    );
  }
}
