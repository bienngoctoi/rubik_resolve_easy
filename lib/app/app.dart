import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../features/home/home_page.dart';
import '../features/home/preview_page.dart';
import '../features/learning/presentation/cubit/course_cubit.dart';
import '../features/learning/presentation/pages/learning_home_page.dart';
import '../features/learning/presentation/pages/lesson_detail_page.dart';
import '../features/settings/settings_cubit.dart';
import '../features/settings/settings_page.dart';
import '../features/simulator/presentation/pages/simulator_page.dart';
import 'routes.dart';
import 'theme/app_theme.dart';

class RubikApp extends StatelessWidget {
  const RubikApp({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: GetIt.instance<SettingsCubit>()),
      BlocProvider.value(value: GetIt.instance<CourseCubit>()),
    ],
    child: BlocSelector<SettingsCubit, StudioSettings, ThemeMode>(
      selector: (settings) => settings.themeMode,
      builder: (context, mode) => MaterialApp(
        title: 'Rubik Studio',
        debugShowCheckedModeBanner: false,
        themeMode: mode,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const HomePage(),
        routes: {
          Routes.simulator: (_) => const SimulatorPage(),
          Routes.settings: (_) => const SettingsPage(),
          Routes.learn: (_) => const LearningHomePage(),
          Routes.lesson: LessonDetailPage.route,
          Routes.scan: (_) => const PreviewPage(feature: Preview.scan),
        },
      ),
    ),
  );
}
