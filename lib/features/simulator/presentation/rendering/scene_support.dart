import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

Future<bool> supportsFlutterScene() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;

  try {
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/android_backend.frag',
    );
    final shader = program.fragmentShader();
    try {
      shader.getUniformFloat('uNativeImpeller');
      return true;
    } finally {
      shader.dispose();
    }
  } on ArgumentError {
    return false;
  } on Exception catch (error) {
    debugPrint('Unable to determine the Android graphics backend: $error');
    return false;
  }
}
