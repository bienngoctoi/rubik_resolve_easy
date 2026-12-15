import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_scene/scene.dart' as scene;
import 'package:vector_math/vector_math.dart' as vm;

import '../../domain/models/cube_color.dart';
import '../../domain/models/cube_layout.dart';
import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/models/cubie_state.dart';
import '../controllers/orbit_camera_controller.dart';
import 'cube_renderer.dart';
import 'rounded_mesh_data.dart';

/// Owns Scene resources. Cubie identities/coordinates come from the domain;
/// this layer only maps them to geometry and transforms, never move rules.
class Cube3DRenderer extends CubeRenderer {
  Cube3DRenderer._(this.world, this.cubeRoot, this.cubieNodes);

  static const _stickerOffset = 0.492;
  static const _stickerDepth = 0.028;

  @override
  double get stickerSurface => 1 + _stickerOffset + _stickerDepth / 2;

  final scene.Scene world;
  final scene.Node cubeRoot;

  /// Separate parents keep each body's stickers attached during layer turns.
  final Map<String, scene.Node> cubieNodes;
  bool _disposed = false;

  static Future<Cube3DRenderer> create() async {
    await scene.Scene.initializeStaticResources().timeout(
      const Duration(seconds: 20),
    );
    final world = scene.Scene()
      ..environmentIntensity = 0.8
      ..exposure = 1.05
      ..directionalLight = scene.DirectionalLight(
        direction: vm.Vector3(-0.7, -1, -0.5),
        intensity: 1.8,
        castsShadow: true,
        shadowCascadeCount: 1,
        shadowMapResolution: 1024,
        shadowMaxDistance: 22,
        shadowDepthBias: 0.0015,
        shadowNormalBias: 0.012,
        shadowSoftness: 0.035,
      );
    final root = scene.Node(name: 'rubik-cube');
    world.add(root);
    final bodyData = roundedBoxData(size: 0.95, radius: 0.065);
    final stickerData = roundedStickerData(depth: _stickerDepth);
    final bodyGeometry = _geometry(bodyData);
    final stickerGeometry = _geometry(stickerData);
    final bodyMaterial = scene.PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.012, 0.016, 0.024, 1)
      ..metallicFactor = 0
      ..roughnessFactor = 0.32;
    final body = scene.Mesh(bodyGeometry, bodyMaterial);
    final stickerMeshes = <CubeColor, scene.Mesh>{
      for (final color in CubeColor.values)
        color: scene.Mesh(
          stickerGeometry,
          scene.PhysicallyBasedMaterial()
            ..baseColorFactor = _linearColor(color)
            ..metallicFactor = 0
            ..roughnessFactor = 0.28,
        ),
    };
    final nodes = <String, scene.Node>{};
    for (final cubie in CubeLayout.solved().cubies) {
      final p = cubie.position;
      final node = scene.Node(
        name: cubie.id,
        localTransform: vm.Matrix4.translationValues(
          p.x.toDouble(),
          p.y.toDouble(),
          p.z.toDouble(),
        ),
      );
      node.add(scene.Node(name: '${cubie.id}-body', mesh: body));
      for (final sticker in cubie.stickers.entries) {
        node.add(
          scene.Node(
            name: '${cubie.id}-${sticker.key.name}',
            localTransform: CubeRenderer.faceTransform(
              sticker.key,
              _stickerOffset,
            ),
            mesh: stickerMeshes[sticker.value],
          ),
        );
      }
      root.add(node);
      nodes[cubie.id] = node;
    }
    return Cube3DRenderer._(world, root, Map.unmodifiable(nodes));
  }

  /// Exact endpoint transforms are reconstructed from integer state, including
  /// orientation. Never round a previously animated floating-point matrix.
  @override
  void synchronize(CubeState state) {
    if (_disposed) throw StateError('The cube renderer is disposed.');
    for (final cubie in state.cubies) {
      cubieNodes[cubie.id]!.localTransform = _pose(cubie);
    }
  }

  @override
  void previewTurn(CubeState before, CubeMove move, double angleRadians) {
    if (_disposed) throw StateError('The cube renderer is disposed.');
    final rotation = CubeRenderer.turnRotation(move, angleRadians);
    for (final cubie in before.cubies) {
      final start = _pose(cubie);
      // Cube root is identity. Pre-multiplying rotates positions and local
      // bases about the layer's world axis through the origin, not in place.
      cubieNodes[cubie.id]!.localTransform = move.affects(cubie.position)
          ? rotation * start
          : start;
    }
  }

  @override
  bool matches(CubeState state) {
    if (_disposed || cubieNodes.length != state.cubies.length) return false;
    for (final cubie in state.cubies) {
      final node = cubieNodes[cubie.id];
      if (node == null || node.parent != cubeRoot) return false;
      final expected = _pose(cubie).storage;
      final actual = node.localTransform.storage;
      for (var i = 0; i < 16; i++) {
        if (actual[i] != expected[i]) return false;
      }
    }
    return true;
  }

  static vm.Matrix4 _pose(CubieState cubie) {
    final result = vm.Matrix4.identity();
    for (var row = 0; row < 3; row++) {
      for (var column = 0; column < 3; column++) {
        result.setEntry(
          row,
          column,
          cubie.orientation.values[row * 3 + column].toDouble(),
        );
      }
    }
    final p = cubie.position;
    result.setTranslation(
      vm.Vector3(p.x.toDouble(), p.y.toDouble(), p.z.toDouble()),
    );
    return result;
  }

  @override
  void render(
    ui.Canvas canvas,
    ui.Size size,
    OrbitCameraController orbit, {
    double pixelRatio = 1,
  }) {
    if (_disposed || size.isEmpty) return;
    world.render(
      cameraFor(size, orbit),
      canvas,
      viewport: ui.Offset.zero & size,
      pixelRatio: pixelRatio.clamp(1, 2),
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    // Scene 0.16 has no public dispose. Detach the graph and release app-held
    // references with this owner; GPU wrappers are reclaimed by the engine.
    world.removeAll();
    cubeRoot.removeAll();
  }

  static scene.MeshGeometry _geometry(RoundedMeshData data) =>
      scene.MeshGeometry.fromArrays(
        positions: data.positions,
        normals: data.normals,
        indices: data.indices,
      );

  static vm.Vector4 _linearColor(CubeColor color) {
    final rgb = switch (color) {
      CubeColor.white => (0.94, 0.96, 1.0),
      CubeColor.yellow => (1.0, 0.82, 0.035),
      CubeColor.red => (0.92, 0.045, 0.085),
      CubeColor.orange => (1.0, 0.32, 0.035),
      CubeColor.green => (0.045, 0.72, 0.36),
      CubeColor.blue => (0.055, 0.34, 0.95),
    };
    double linear(double c) => c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    return vm.Vector4(linear(rgb.$1), linear(rgb.$2), linear(rgb.$3), 1);
  }
}
