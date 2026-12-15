import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../../features/simulator/presentation/cubit/simulator_cubit.dart';
import '../../features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import '../../features/simulator/presentation/rendering/cube_3d_renderer.dart';
import '../../features/simulator/presentation/rendering/cube_renderer.dart';
import '../../features/simulator/presentation/rendering/scene_support.dart';

/// Each simulator route owns its Cubit and renderer. GPU resources are never
/// placed in a process-wide singleton, allowing a clean screen teardown.
void configureDependencies() {
  final getIt = GetIt.instance;
  if (!getIt.isRegistered<SimulatorCubit>()) {
    getIt.registerFactory<SimulatorCubit>(
      () => SimulatorCubit(_createRenderer),
    );
  }
}

Future<CubeRenderer> _createRenderer() async {
  if (!await supportsFlutterScene()) {
    if (kDebugMode) debugPrint('Rubik Studio using Android Canvas renderer');
    return CanvasCubeRenderer();
  }
  return Cube3DRenderer.create();
}
