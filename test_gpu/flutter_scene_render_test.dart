import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_scene/scene.dart' as scene;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

// Run separately with both --enable-impeller and --enable-flutter-gpu.
// This test deliberately fails if GPU rendering is unavailable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GPU renders geometry, PBR lighting and a changed camera', () async {
    await scene.Scene.initializeStaticResources().timeout(
      const Duration(seconds: 20),
    );
    final world = scene.Scene();
    final camera = scene.PerspectiveCamera(
      position: vm.Vector3(3, 2, -5),
      target: vm.Vector3.zero(),
    );
    final empty = await _render(world, camera);
    final geometry = scene.CuboidGeometry(vm.Vector3(1.4, 0.8, 1));
    final cubie = scene.Node(
      mesh: scene.Mesh(
        geometry,
        scene.UnlitMaterial()..baseColorFactor = vm.Vector4(1, 0, 0, 1),
      ),
    );
    world.add(cubie);

    final unlit = await _render(world, camera);
    expect(_redPixels(unlit), greaterThan(100));
    expect(_changedPixels(empty, unlit), greaterThan(100));

    world.remove(cubie);
    world.add(
      scene.Node(
        mesh: scene.Mesh(
          geometry,
          scene.PhysicallyBasedMaterial()
            ..baseColorFactor = vm.Vector4(1, 0.05, 0.02, 1)
            ..metallicFactor = 0
            ..roughnessFactor = 0.4,
        ),
      ),
    );
    final pbr = await _render(world, camera);
    expect(_redPixels(pbr), greaterThan(100));
    expect(_changedPixels(unlit, pbr), greaterThan(100));

    camera.position = vm.Vector3(-4, 3, -3);
    final orbited = await _render(world, camera);
    expect(_redPixels(orbited), greaterThan(100));
    expect(_changedPixels(pbr, orbited), greaterThan(100));
    world.removeAll();
  });
}

Future<ByteData> _render(
  scene.Scene world,
  scene.PerspectiveCamera camera,
) async {
  final recorder = ui.PictureRecorder();
  world.render(
    camera,
    ui.Canvas(recorder),
    viewport: const ui.Rect.fromLTWH(0, 0, 128, 128),
    pixelRatio: 1,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(128, 128);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bytes == null) {
      fail('GPU image readback returned no pixels.');
    }
    return bytes;
  } finally {
    image.dispose();
    picture.dispose();
  }
}

int _redPixels(ByteData pixels) {
  var count = 0;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    final red = pixels.getUint8(i);
    if (red > 80 &&
        red > pixels.getUint8(i + 1) + 30 &&
        red > pixels.getUint8(i + 2) + 30 &&
        pixels.getUint8(i + 3) > 0) {
      count++;
    }
  }
  return count;
}

int _changedPixels(ByteData before, ByteData after) {
  var count = 0;
  for (var i = 0; i < before.lengthInBytes; i += 4) {
    if ((before.getUint8(i) - after.getUint8(i)).abs() > 10 ||
        (before.getUint8(i + 1) - after.getUint8(i + 1)).abs() > 10 ||
        (before.getUint8(i + 2) - after.getUint8(i + 2)).abs() > 10 ||
        (before.getUint8(i + 3) - after.getUint8(i + 3)).abs() > 10) {
      count++;
    }
  }
  return count;
}
