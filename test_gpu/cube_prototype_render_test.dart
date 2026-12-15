import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_3d_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '26 cubies render with colors, shadows and an orbiting camera',
    () async {
      final renderer = await Cube3DRenderer.create();
      addTearDown(renderer.dispose);
      expect(renderer.cubieNodes.length, 26);
      final camera = OrbitCameraController();
      final front = await _render(renderer, camera, 'cube_default');
      expect(
        _count(front, (r, g, b) => g > r * 1.35 && g > b * 1.2),
        greaterThan(4000),
      );
      expect(
        _count(front, (r, g, b) => r > g * 1.6 && r > b * 1.4),
        greaterThan(4000),
      );
      expect(
        _count(front, (r, g, b) => r > 160 && g > 160 && b > 160),
        greaterThan(4000),
      );

      renderer.world.directionalLight!.castsShadow = false;
      final noShadows = await _render(renderer, camera, 'cube_without_shadows');
      expect(_different(front, noShadows), greaterThan(50));
      renderer.world.directionalLight!.castsShadow = true;

      camera.orbit(3.141592653589793, -0.96);
      camera.advance(2);
      final back = await _render(renderer, camera, 'cube_reverse');
      expect(_different(front, back), greaterThan(10000));
      expect(
        _count(back, (r, g, b) => b > r * 1.4 && b > g * 1.25),
        greaterThan(4000),
      );
      expect(
        _count(back, (r, g, b) => r > 90 && g > 70 && b < 80 && r < g * 1.6),
        greaterThan(4000),
      );
    },
  );
}

Future<ByteData> _render(
  Cube3DRenderer renderer,
  OrbitCameraController camera,
  String name,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawColor(const ui.Color(0xFF111C2A), ui.BlendMode.src);
  renderer.render(canvas, const ui.Size(600, 600), camera);
  final picture = recorder.endRecording();
  final image = await picture.toImage(600, 600);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('build/phase1_preview')
      ..createSync(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(png!.buffer.asUint8List());
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
    picture.dispose();
  }
}

int _count(ByteData data, bool Function(int, int, int) accepts) {
  var count = 0;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (accepts(data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2))) {
      count++;
    }
  }
  return count;
}

int _different(ByteData a, ByteData b) {
  var count = 0;
  for (var i = 0; i < a.lengthInBytes; i += 4) {
    if ((a.getUint8(i) - b.getUint8(i)).abs() > 5 ||
        (a.getUint8(i + 1) - b.getUint8(i + 1)).abs() > 5 ||
        (a.getUint8(i + 2) - b.getUint8(i + 2)).abs() > 5) {
      count++;
    }
  }
  return count;
}
