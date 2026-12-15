import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_scene/scene.dart' as scene;
import 'package:vector_math/vector_math.dart' as vm;

import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../controllers/cube_animation_controller.dart';
import '../controllers/orbit_camera_controller.dart';

abstract class CubeRenderer implements CubeAnimationTarget {
  double get stickerSurface;

  final _camera = scene.PerspectiveCamera(
    target: vm.Vector3.zero(),
    fovRadiansY: 38 * math.pi / 180,
    fovNear: 0.1,
    fovFar: 40,
  );

  void render(
    ui.Canvas canvas,
    ui.Size size,
    OrbitCameraController orbit, {
    double pixelRatio = 1,
  });

  void dispose();

  scene.PerspectiveCamera cameraFor(ui.Size size, OrbitCameraController orbit) {
    final distance = orbit.distance * math.max(1.0, size.height / size.width);
    final horizontal = distance * math.cos(orbit.pitch);
    _camera.position.setValues(
      horizontal * math.sin(orbit.yaw),
      distance * math.sin(orbit.pitch),
      horizontal * math.cos(orbit.yaw),
    );
    _camera.fovFar = math.max(40, distance + 6);
    return _camera;
  }

  static vm.Matrix4 turnRotation(CubeMove move, double angleRadians) {
    if (!angleRadians.isFinite) throw ArgumentError.value(angleRadians);
    return switch (move.axis) {
      0 => vm.Matrix4.rotationX(angleRadians),
      1 => vm.Matrix4.rotationY(angleRadians),
      _ => vm.Matrix4.rotationZ(angleRadians),
    };
  }

  static vm.Matrix4 faceTransform(CubeFace face, double offset) {
    final rotation = switch (face) {
      CubeFace.front => vm.Matrix4.identity(),
      CubeFace.back => vm.Matrix4.rotationY(math.pi),
      CubeFace.right => vm.Matrix4.rotationY(math.pi / 2),
      CubeFace.left => vm.Matrix4.rotationY(-math.pi / 2),
      CubeFace.up => vm.Matrix4.rotationX(-math.pi / 2),
      CubeFace.down => vm.Matrix4.rotationX(math.pi / 2),
    };
    rotation.setTranslationRaw(
      face.normalX * offset,
      face.normalY * offset,
      face.normalZ * offset,
    );
    return rotation;
  }
}
