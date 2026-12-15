import 'package:flutter/foundation.dart';

import 'canvas_cube_renderer.dart';
import 'cube_3d_renderer.dart';
import 'cube_renderer.dart';
import 'scene_support.dart';

Future<CubeRenderer> createPlatformRenderer() async {
  if (!await supportsFlutterScene()) {
    if (kDebugMode) debugPrint('Rubik Studio using Android Canvas renderer');
    return CanvasCubeRenderer();
  }
  try {
    return await Cube3DRenderer.create();
  } catch (error) {
    if (!kIsWeb) rethrow;
    debugPrint('WebGL initialization failed: $error');
    return CanvasCubeRenderer();
  }
}
