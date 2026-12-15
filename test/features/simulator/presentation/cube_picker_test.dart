import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_picker.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  final solved = CubeState.solved();

  test('the same upward screen drag selects a different face after orbit', () {
    const size = Size.square(400);
    final renderer = CanvasCubeRenderer();
    addTearDown(renderer.dispose);
    final orbit = OrbitCameraController();
    for (final (yaw, expected) in [
      (0.0, CubeFace.right),
      (math.pi / 2, CubeFace.back),
    ]) {
      orbit.orbit(yaw - orbit.yaw, -orbit.pitch);
      orbit.advance(2);
      final picker = CubePicker(renderer.cameraFor(size, orbit), size);
      final hit = picker.pick(solved, const Offset(115, 200))!;
      expect(
        picker.resolve(hit, const Offset(0, -80))!.move,
        CubeMove(expected),
      );
    }
  });

  for (final reverse in [false, true]) {
    final size = reverse ? const Size(390, 640) : const Size(640, 420);
    final horizontal = reverse ? CubeFace.left : CubeFace.right;
    final vertical = reverse ? CubeFace.down : CubeFace.up;
    final depth = reverse ? CubeFace.back : CubeFace.front;
    final sign = reverse ? -1.0 : 1.0;
    final faces = [horizontal, vertical, depth];

    group('picking from ${faces.map((face) => face.letter).join()}', () {
      late CubePicker picker;
      late vm.Matrix4 view;

      setUp(() {
        final renderer = CanvasCubeRenderer();
        addTearDown(renderer.dispose);
        final orbit = OrbitCameraController();
        if (reverse) {
          orbit.orbit(math.pi, -2 * orbit.pitch);
          orbit.zoomBy(1.15);
          orbit.advance(2);
        }
        final camera = renderer.cameraFor(size, orbit);
        view = camera.getViewTransform(size);
        picker = CubePicker(camera, size);
      });

      Offset project(vm.Vector3 world) {
        final ndc = view.perspectiveTransform(world.clone());
        return Offset(
          (1 + ndc.x) * size.width / 2,
          (1 - ndc.y) * size.height / 2,
        );
      }

      for (final face in faces) {
        test('all nine ${face.letter} stickers map to the visible cubies', () {
          final pieces = solved.cubies.where(
            (cubie) => cubie.worldStickers.containsKey(face),
          );
          expect(pieces, hasLength(9));
          for (final cubie in pieces) {
            final position = cubie.position;
            final world = vm.Vector3(
              position.x + 0.5 * face.normalX,
              position.y + 0.5 * face.normalY,
              position.z + 0.5 * face.normalZ,
            );
            final hit = picker.pick(solved, project(world))!;
            expect(hit.face, face);
            expect(hit.cubie.id, cubie.id);
            expect(hit.point.distanceTo(world), lessThan(0.08));
            if (cubie.worldStickers.length == 1) {
              expect(picker.resolve(hit, const Offset(60, 0)), isNull);
              expect(picker.resolve(hit, const Offset(0, 60)), isNull);
            }
          }
        });
      }

      final alongX = vm.Vector3(1, 0, 0);
      final alongY = vm.Vector3(0, 1, 0);
      final alongZ = vm.Vector3(0, 0, 1);
      for (final (face, point, layer, tangent) in [
        (depth, vm.Vector3(0, 1, 1.5), vertical, -alongX),
        (depth, vm.Vector3(1, 0, 1.5), horizontal, alongY),
        (vertical, vm.Vector3(0, 1.5, 1), depth, alongX),
        (vertical, vm.Vector3(1, 1.5, 0), horizontal, -alongZ),
        (horizontal, vm.Vector3(1.5, 1, 0), vertical, alongZ),
        (horizontal, vm.Vector3(1.5, 0, 1), depth, -alongY),
        (depth, vm.Vector3(1, 1, 1.5), vertical, -alongX),
        (depth, vm.Vector3(1, 1, 1.5), horizontal, alongY),
      ]) {
        test(
          '${face.letter} at $point resolves both directions of ${layer.letter}',
          () {
            final world = point * sign;
            final start = project(world);
            final hit = picker.pick(solved, start)!;
            expect(hit.face, face);
            final direction = project(world + tangent) - start;
            final delta = direction * (64 / direction.distance);
            final clockwise = picker.resolve(hit, delta)!;
            final inverse = picker.resolve(hit, -delta)!;
            expect(clockwise.move, CubeMove(layer));
            expect(inverse.move, CubeMove(layer, 3));
            expect(clockwise.quarterTurns(delta), greaterThan(0));
            expect(clockwise.quarterTurns(Offset.zero), 0);
            expect(clockwise.quarterTurns(-delta), lessThan(0));
            expect(inverse.quarterTurns(-delta), lessThan(0));
          },
        );
      }

      test('misses, nonfinite touches and tiny drags do not turn layers', () {
        expect(picker.pick(solved, Offset.zero), isNull);
        expect(picker.pick(solved, const Offset(-1, -1)), isNull);
        expect(picker.pick(solved, const Offset(double.nan, 30)), isNull);
        final hit = picker.pick(
          solved,
          project(vm.Vector3(0, sign, 1.5 * sign)),
        )!;
        expect(picker.resolve(hit, Offset.zero), isNull);
        expect(picker.resolve(hit, const Offset(0.1, 0.1)), isNull);
        expect(picker.resolve(hit, const Offset(20, double.infinity)), isNull);
      });

      test(
        'a moved edge keeps its identity when picked at its new location',
        () {
          final state = const CubeEngine().apply(solved, CubeMove(CubeFace.up));
          final world = vm.Vector3(0, 1, 1.5 * sign);
          final hit = picker.pick(state, project(world))!;
          expect(hit.cubie.id, reverse ? 'cubie_-1_1_0' : 'cubie_1_1_0');
          expect(hit.face, depth);
          final delta = project(world - alongX * sign) - project(world);
          expect(picker.resolve(hit, delta)!.move, CubeMove(CubeFace.up));
        },
      );
    });
  }
}
