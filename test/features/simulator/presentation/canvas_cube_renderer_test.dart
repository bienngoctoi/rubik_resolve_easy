import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_state_codec.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Canvas shows the opposite sticker colors after orbiting', () async {
    final renderer = CanvasCubeRenderer();
    addTearDown(renderer.dispose);
    final camera = OrbitCameraController();
    final front = await _pixels(renderer, camera);
    camera.orbit(math.pi, -2 * camera.pitch);
    camera.advance(2);
    final back = await _pixels(renderer, camera);

    bool isGreen(int red, int green, int blue) =>
        green > 80 && green > red * 1.4 && green > blue * 1.2;
    bool isBlue(int red, int green, int blue) =>
        blue > 80 && blue > red * 1.4 && blue > green * 1.2;
    expect(_count(front, isGreen), greaterThan(_count(back, isGreen) + 500));
    expect(_count(back, isBlue), greaterThan(_count(front, isBlue) + 500));
  });

  test('Canvas restores a scrambled snapshot with identical pixels', () async {
    const codec = CubeStateCodec();
    final renderer = CanvasCubeRenderer();
    addTearDown(renderer.dispose);
    final camera = OrbitCameraController();
    final animation = CubeAnimationController(target: renderer);
    addTearDown(animation.dispose);
    final scramble = const CubeScrambler().scramble(random: math.Random(31));
    animation.enqueueAll(scramble.moves);
    animation.advance(20);
    final committed = await _pixels(renderer, camera);
    final snapshot = codec.encode(animation.cubeState);
    animation.reset();
    expect(listEquals(await _pixels(renderer, camera), committed), isFalse);
    renderer.synchronize(codec.decode(snapshot));
    expect(renderer.matches(scramble.state), isTrue);
    expect(listEquals(await _pixels(renderer, camera), committed), isTrue);
  });

  test('Canvas previews a turn and restores the solved view on undo', () async {
    final renderer = CanvasCubeRenderer();
    addTearDown(renderer.dispose);
    final animation = CubeAnimationController(
      target: renderer,
      quarterTurnDuration: const Duration(seconds: 1),
    );
    addTearDown(animation.dispose);
    final camera = OrbitCameraController();
    final solved = await _pixels(renderer, camera);

    animation.enqueue(CubeMove(CubeFace.right));
    animation.advance(0.5);
    final preview = await _pixels(renderer, camera);
    expect(listEquals(preview, solved), isFalse);
    animation.advance(0.5);
    final turned = await _pixels(renderer, camera);
    expect(listEquals(turned, preview), isFalse);
    expect(listEquals(turned, solved), isFalse);
    expect(animation.canUndo, isTrue);

    animation.undo();
    animation.advance(1);
    expect(animation.cubeState.isSolved, isTrue);
    expect(listEquals(await _pixels(renderer, camera), solved), isTrue);
  });
}

Future<Uint8List> _pixels(
  CanvasCubeRenderer renderer,
  OrbitCameraController camera,
) async {
  final recorder = ui.PictureRecorder();
  renderer.render(ui.Canvas(recorder), const ui.Size.square(240), camera);
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  final image = await picture.toImage(240, 240);
  addTearDown(image.dispose);
  return Uint8List.sublistView((await image.toByteData())!);
}

int _count(Uint8List pixels, bool Function(int, int, int) matches) {
  var count = 0;
  for (var offset = 0; offset < pixels.length; offset += 4) {
    if (matches(pixels[offset], pixels[offset + 1], pixels[offset + 2])) {
      count++;
    }
  }
  return count;
}
