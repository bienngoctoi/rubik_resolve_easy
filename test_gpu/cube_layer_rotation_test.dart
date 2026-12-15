import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_state_codec.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_3d_renderer.dart';

// Run with --enable-impeller --enable-flutter-gpu. These tests use real Scene
// nodes and rendered pixels, including a partially rotated physical layer.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const engine = CubeEngine();

  test(
    'R layer rotates exactly nine cubies about X and returns with R prime',
    () async {
      final renderer = await Cube3DRenderer.create();
      addTearDown(renderer.dispose);
      final animation = CubeAnimationController(target: renderer);
      addTearDown(animation.dispose);
      final camera = OrbitCameraController();
      final solved = animation.cubeState;
      final initial = {
        for (final node in renderer.cubieNodes.entries)
          node.key: node.value.localTransform.storage.toList(),
      };
      final before = await _render(renderer, camera, 'r_before');

      final move = CubeMove(CubeFace.right);
      animation.enqueue(move);
      animation.advance(0.12); // Half the 240 ms duration: eased angle = -45°.
      expect(animation.cubeState, solved);
      expect(animation.history, isEmpty);
      expect(renderer.matches(solved), isFalse);

      var changed = 0;
      for (final cubie in solved.cubies) {
        final node = renderer.cubieNodes[cubie.id]!;
        final actual = node.localTransform.storage;
        final original = initial[cubie.id]!;
        final differs = List.generate(
          16,
          (i) => i,
        ).any((i) => actual[i] != original[i]);
        if (differs) changed++;
        // This fixture deliberately selects x=+1 independently of affects().
        expect(differs, cubie.position.x == 1, reason: cubie.id);
        expect(node.parent, same(renderer.cubeRoot));
        if (cubie.position.x != 1) {
          expect(actual, orderedEquals(original));
        }
      }
      expect(changed, 9);

      final halfRoot = math.sqrt(0.5);
      final corner = renderer.cubieNodes['cubie_1_1_1']!;
      // R(-45°) * (1,1,1) = (1,sqrt(2),0). A spin in place or a
      // translation-after-rotation bug cannot satisfy these independent values.
      expect(corner.localTransform.entry(0, 3), closeTo(1, 0.000001));
      expect(
        corner.localTransform.entry(1, 3),
        closeTo(math.sqrt(2), 0.000001),
      );
      expect(corner.localTransform.entry(2, 3), closeTo(0, 0.000001));
      expect(corner.localTransform.entry(1, 1), closeTo(halfRoot, 0.000001));
      expect(corner.localTransform.entry(2, 1), closeTo(-halfRoot, 0.000001));
      expect(corner.localTransform.entry(1, 2), closeTo(halfRoot, 0.000001));
      expect(corner.localTransform.entry(2, 2), closeTo(halfRoot, 0.000001));

      final middle = await _render(renderer, camera, 'r_mid_45_degrees');
      expect(_different(before, middle), greaterThan(1000));
      animation.advance(0.12);
      expect(animation.cubeState, engine.apply(solved, move));
      expect(renderer.matches(animation.cubeState), isTrue);
      expect(_allTransformsAreIntegral(renderer), isTrue);
      expect(corner.localTransform.entry(0, 3), 1);
      expect(corner.localTransform.entry(1, 3), 1);
      expect(corner.localTransform.entry(2, 3), -1);
      // The white sticker (+Y initially) is now on -Z; the green (+Z)
      // sticker is now on +Y. Sticker meshes remain attached to the cubie.
      final white = corner.children.singleWhere(
        (node) => node.name.endsWith('-up'),
      );
      final green = corner.children.singleWhere(
        (node) => node.name.endsWith('-front'),
      );
      expect(white.globalTransform.entry(0, 2), closeTo(0, 0.000001));
      expect(white.globalTransform.entry(1, 2), closeTo(0, 0.000001));
      expect(white.globalTransform.entry(2, 2), closeTo(-1, 0.000001));
      expect(green.globalTransform.entry(0, 2), closeTo(0, 0.000001));
      expect(green.globalTransform.entry(1, 2), closeTo(1, 0.000001));
      expect(green.globalTransform.entry(2, 2), closeTo(0, 0.000001));
      final after = await _render(renderer, camera, 'r_after');
      expect(_different(before, after), greaterThan(1000));
      expect(_different(middle, after), greaterThan(1000));

      animation.enqueue(move.inverse);
      animation.advance(1);
      expect(animation.cubeState, solved);
      expect(renderer.matches(solved), isTrue);
      final restored = await _render(renderer, camera, 'r_restored');
      expect(_different(before, restored), lessThan(100));
      expect(camera.yaw, OrbitCameraController.defaultYaw);
      expect(camera.pitch, OrbitCameraController.defaultPitch);
      expect(camera.distance, OrbitCameraController.defaultDistance);
    },
  );

  test(
    'all eighteen turn endpoints match the engine after an oriented scramble',
    () async {
      final renderer = await Cube3DRenderer.create();
      addTearDown(renderer.dispose);
      final solved = CubeState.solved();
      final start = engine.applySequence(solved, [
        CubeMove(CubeFace.right),
        CubeMove(CubeFace.up),
        CubeMove(CubeFace.front, 3),
        CubeMove(CubeFace.back, 2),
      ]);
      for (final face in CubeFace.values) {
        final camera = OrbitCameraController();
        if ([CubeFace.left, CubeFace.back, CubeFace.down].contains(face)) {
          camera.orbit(math.pi, -0.96);
          camera.advance(2);
        }
        renderer.synchronize(start);
        final before = await _render(
          renderer,
          camera,
          '${_letter(face)}_start',
        );
        for (final turns in [1, 2, 3]) {
          final move = CubeMove(face, turns);
          renderer.synchronize(start);
          renderer.previewTurn(start, move, move.radians / 2);
          final expected = engine.apply(start, move);
          renderer.previewTurn(start, move, move.radians);
          renderer.synchronize(expected);
          expect(renderer.matches(expected), isTrue, reason: move.notation);
          expect(
            _allTransformsAreIntegral(renderer),
            isTrue,
            reason: move.notation,
          );
          if (turns == 1) {
            final after = await _render(
              renderer,
              camera,
              '${_letter(face)}_quarter',
            );
            expect(
              _different(before, after),
              greaterThan(1000),
              reason: move.notation,
            );
          }
        }
      }
    },
  );

  test('Scene restores exact transforms and pixels from a snapshot', () async {
    const codec = CubeStateCodec();
    final renderer = await Cube3DRenderer.create();
    addTearDown(renderer.dispose);
    final camera = OrbitCameraController();
    final scramble = const CubeScrambler().scramble(random: math.Random(31));
    renderer.synchronize(scramble.state);
    final before = await _render(renderer, camera, 'snapshot_before');
    final snapshot = codec.encode(scramble.state);
    renderer.synchronize(CubeState.solved());
    expect(renderer.matches(scramble.state), isFalse);
    renderer.synchronize(codec.decode(snapshot));
    expect(renderer.matches(scramble.state), isTrue);
    expect(_allTransformsAreIntegral(renderer), isTrue);
    final after = await _render(renderer, camera, 'snapshot_restored');
    expect(_different(before, after), lessThan(100));
  });

  test(
    'one thousand turns and their inverses snap exactly without visual drift',
    () async {
      final renderer = await Cube3DRenderer.create();
      addTearDown(renderer.dispose);
      final animation = CubeAnimationController(target: renderer);
      addTearDown(animation.dispose);
      final solved = animation.cubeState;
      final sequence = const CubeScrambler().generate(
        length: 1000,
        random: math.Random(71),
      );
      var expected = solved;
      for (final move in sequence) {
        animation.enqueue(move);
        animation.advance(1);
        expected = engine.apply(expected, move);
        expect(animation.cubeState, expected);
        expect(renderer.matches(expected), isTrue);
        expect(_allTransformsAreIntegral(renderer), isTrue);
      }
      expect(animation.history, orderedEquals(sequence));
      final camera = OrbitCameraController();
      await _render(renderer, camera, 'after_1000_turns');
      animation.enqueueAll(sequence.reversed.map((move) => move.inverse));
      animation.advance(1000);
      expect(animation.isBusy, isFalse);
      expect(animation.cubeState, solved);
      expect(renderer.matches(solved), isTrue);
      expect(_allTransformsAreIntegral(renderer), isTrue);
      await _render(renderer, camera, 'after_1000_inverse_turns');
    },
  );

  test(
    'real renderer remains synchronized through queue cancel undo redo and reset',
    () async {
      final renderer = await Cube3DRenderer.create();
      addTearDown(renderer.dispose);
      final animation = CubeAnimationController(target: renderer);
      addTearDown(animation.dispose);
      final sequence = [
        CubeMove(CubeFace.right),
        CubeMove(CubeFace.up, 3),
        CubeMove(CubeFace.front, 2),
      ];
      animation.enqueueAll(sequence);
      animation.advance(0.29); // R committed, U' in progress, F2 pending.
      final committed = engine.apply(CubeState.solved(), sequence.first);
      expect(animation.cubeState, committed);
      expect(renderer.matches(committed), isFalse);
      animation.cancelActive();
      expect(animation.pendingCount, 0);
      expect(animation.history, [sequence.first]);
      expect(renderer.matches(committed), isTrue);

      animation.enqueueAll(sequence.skip(1));
      animation.advance(2);
      final finalState = engine.applySequence(CubeState.solved(), sequence);
      expect(animation.cubeState, finalState);
      expect(animation.history, orderedEquals(sequence));
      expect(renderer.matches(finalState), isTrue);
      animation.undo();
      animation.advance(1);
      expect(
        animation.cubeState,
        engine.applySequence(CubeState.solved(), sequence.take(2)),
      );
      expect(renderer.matches(animation.cubeState), isTrue);
      animation.redo();
      animation.advance(1);
      expect(animation.cubeState, finalState);
      expect(renderer.matches(finalState), isTrue);

      animation.enqueue(CubeMove(CubeFace.left));
      animation.advance(0.1);
      animation.reset();
      expect(animation.cubeState, CubeState.solved());
      expect(renderer.matches(animation.cubeState), isTrue);
      expect(animation.history, isEmpty);
      expect(animation.isBusy, isFalse);
      expect(_allTransformsAreIntegral(renderer), isTrue);
      await _render(
        renderer,
        OrbitCameraController(),
        'reset_after_queued_moves',
      );
    },
  );
}

bool _allTransformsAreIntegral(Cube3DRenderer renderer) =>
    renderer.cubieNodes.values.every(
      (node) => node.localTransform.storage.every(
        (value) => value.isFinite && value == value.roundToDouble(),
      ),
    );

String _letter(CubeFace face) => CubeMove(face).notation.toLowerCase();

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
    final directory = Directory('build/phase2_preview');
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png').writeAsBytes(
      png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
    picture.dispose();
  }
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
