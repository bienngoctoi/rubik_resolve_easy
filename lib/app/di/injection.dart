import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/learning/presentation/cubit/course_cubit.dart';
import '../../features/settings/settings_cubit.dart';
import '../../features/simulator/presentation/cubit/simulator_cubit.dart';
import '../../features/simulator/presentation/rendering/renderer_factory.dart';

void configureDependencies({SharedPreferencesAsync? storage}) {
  final getIt = GetIt.instance;
  if (!getIt.isRegistered<CourseCubit>()) {
    getIt.registerSingleton(
      CourseCubit(storage: storage),
      dispose: (course) => course.close(),
    );
  }
  if (!getIt.isRegistered<SettingsCubit>()) {
    getIt.registerSingleton(
      SettingsCubit(storage: storage),
      dispose: (settings) => settings.close(),
    );
  }
  if (!getIt.isRegistered<SimulatorCubit>(instanceName: 'learning')) {
    getIt.registerFactory<SimulatorCubit>(
      () => SimulatorCubit(createPlatformRenderer),
      instanceName: 'learning',
    );
  }
  if (!getIt.isRegistered<SimulatorCubit>()) {
    getIt.registerFactory<SimulatorCubit>(() {
      final settings = getIt<SettingsCubit>();
      return SimulatorCubit(
        createPlatformRenderer,
        onUserMove: () {
          final preferences = settings.state;
          if (preferences.sound) SystemSound.play(SystemSoundType.click);
          if (preferences.haptics) HapticFeedback.lightImpact();
          settings.recordMove();
        },
        onSolved: settings.recordSolve,
      );
    });
  }
}
