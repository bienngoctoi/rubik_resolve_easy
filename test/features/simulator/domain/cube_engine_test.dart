import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_color.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_orientation.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_definition.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/grid_position.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';

void main() {
  const engine = CubeEngine();
  final solved = CubeState.solved();

  // These fixtures come from outside-view clockwise face turns, not from
  // CubeEngine or its rotation helper. Inverse/four-turn checks alone cannot
  // detect an engine that reverses all six move directions consistently.
  final fixtures = [
    (
      face: CubeFace.up,
      cornerId: 'cubie_1_1_1',
      cornerPosition: GridPosition(-1, 1, 1),
      cornerStickers: {
        CubeFace.up: CubeColor.white,
        CubeFace.left: CubeColor.green,
        CubeFace.front: CubeColor.red,
      },
      edgeId: 'cubie_0_1_1',
      edgePosition: GridPosition(-1, 1, 0),
      edgeStickers: {
        CubeFace.up: CubeColor.white,
        CubeFace.left: CubeColor.green,
      },
      rotation: [0, 0, -1, 0, 1, 0, 1, 0, 0],
    ),
    (
      face: CubeFace.down,
      cornerId: 'cubie_1_-1_1',
      cornerPosition: GridPosition(1, -1, -1),
      cornerStickers: {
        CubeFace.down: CubeColor.yellow,
        CubeFace.right: CubeColor.green,
        CubeFace.back: CubeColor.red,
      },
      edgeId: 'cubie_0_-1_1',
      edgePosition: GridPosition(1, -1, 0),
      edgeStickers: {
        CubeFace.down: CubeColor.yellow,
        CubeFace.right: CubeColor.green,
      },
      rotation: [0, 0, 1, 0, 1, 0, -1, 0, 0],
    ),
    (
      face: CubeFace.left,
      cornerId: 'cubie_-1_1_1',
      cornerPosition: GridPosition(-1, -1, 1),
      cornerStickers: {
        CubeFace.left: CubeColor.orange,
        CubeFace.down: CubeColor.green,
        CubeFace.front: CubeColor.white,
      },
      edgeId: 'cubie_-1_1_0',
      edgePosition: GridPosition(-1, 0, 1),
      edgeStickers: {
        CubeFace.left: CubeColor.orange,
        CubeFace.front: CubeColor.white,
      },
      rotation: [1, 0, 0, 0, 0, -1, 0, 1, 0],
    ),
    (
      face: CubeFace.right,
      cornerId: 'cubie_1_1_1',
      cornerPosition: GridPosition(1, 1, -1),
      cornerStickers: {
        CubeFace.right: CubeColor.red,
        CubeFace.up: CubeColor.green,
        CubeFace.back: CubeColor.white,
      },
      edgeId: 'cubie_1_1_0',
      edgePosition: GridPosition(1, 0, -1),
      edgeStickers: {
        CubeFace.right: CubeColor.red,
        CubeFace.back: CubeColor.white,
      },
      rotation: [1, 0, 0, 0, 0, 1, 0, -1, 0],
    ),
    (
      face: CubeFace.front,
      cornerId: 'cubie_1_1_1',
      cornerPosition: GridPosition(1, -1, 1),
      cornerStickers: {
        CubeFace.front: CubeColor.green,
        CubeFace.down: CubeColor.red,
        CubeFace.right: CubeColor.white,
      },
      edgeId: 'cubie_0_1_1',
      edgePosition: GridPosition(1, 0, 1),
      edgeStickers: {
        CubeFace.front: CubeColor.green,
        CubeFace.right: CubeColor.white,
      },
      rotation: [0, 1, 0, -1, 0, 0, 0, 0, 1],
    ),
    (
      face: CubeFace.back,
      cornerId: 'cubie_1_1_-1',
      cornerPosition: GridPosition(-1, 1, -1),
      cornerStickers: {
        CubeFace.back: CubeColor.blue,
        CubeFace.up: CubeColor.red,
        CubeFace.left: CubeColor.white,
      },
      edgeId: 'cubie_0_1_-1',
      edgePosition: GridPosition(-1, 0, -1),
      edgeStickers: {
        CubeFace.back: CubeColor.blue,
        CubeFace.left: CubeColor.white,
      },
      rotation: [0, -1, 0, 1, 0, 0, 0, 0, 1],
    ),
  ];

  for (final fixture in fixtures) {
    final move = CubeMove(fixture.face);
    group(move.notation, () {
      test(
        'clockwise turn has independently expected cubie and sticker poses',
        () {
          final result = engine.apply(solved, move);
          final corner = result.cubieById(fixture.cornerId);
          final edge = result.cubieById(fixture.edgeId);
          expect(corner.position, fixture.cornerPosition);
          expect(corner.worldStickers, fixture.cornerStickers);
          expect(corner.orientation.values, fixture.rotation);
          expect(edge.position, fixture.edgePosition);
          expect(edge.worldStickers, fixture.edgeStickers);
          expect(edge.orientation.values, fixture.rotation);
          expect(result.isSolved, isFalse);

          final affected = solved.cubies.where(
            (cubie) => move.affects(cubie.position),
          );
          expect(affected, hasLength(9));
          expect(
            result.cubies.where((cubie) => cubie != solved.cubieById(cubie.id)),
            hasLength(9),
          );
          for (final cubie in solved.cubies) {
            final next = result.cubieById(cubie.id);
            expect(identical(next.definition, cubie.definition), isTrue);
            if (!move.affects(cubie.position)) {
              expect(identical(next, cubie), isTrue);
            }
          }
          _expectInvariants(result, solved);
        },
      );

      test(
        'quarter, prime and double moves each followed by inverse restore exact state',
        () {
          for (var turns = 1; turns <= 3; turns++) {
            final turn = CubeMove(fixture.face, turns);
            expect(engine.applySequence(solved, [turn, turn.inverse]), solved);
          }
          expect(engine.applySequence(solved, [move.inverse, move]), solved);
        },
      );

      test('four quarter turns restore positions and orientations', () {
        expect(engine.applySequence(solved, List.filled(4, move)), solved);
      });

      test('double is two quarters and prime is three quarters', () {
        expect(
          engine.applySequence(solved, [move, move]),
          engine.apply(solved, CubeMove(fixture.face, 2)),
        );
        expect(
          engine.applySequence(solved, [move, move, move]),
          engine.apply(solved, CubeMove(fixture.face, 3)),
        );
      });
    });
  }

  test(
    'mixed sequence and reverse inverses restore exact state without mutating input',
    () {
      final moves = const CubeMoveParser().parse(
        "R U2 F' L D B2 R' F U L2 D' B",
      );
      final snapshot = CubeState.solved();
      final after = engine.applySequence(solved, moves);
      expect(after.isSolved, isFalse);
      expect(solved, snapshot);
      expect(
        engine.applySequence(after, moves.reversed.map((move) => move.inverse)),
        solved,
      );
      expect(engine.applySequence(solved, const []), same(solved));
    },
  );

  test(
    'six repeats of the R U R-prime U-prime commutator restore the cube',
    () {
      final sequence = const CubeMoveParser().parse("R U R' U'");
      expect(
        engine.applySequence(solved, [for (var i = 0; i < 6; i++) ...sequence]),
        solved,
      );
    },
  );

  test('1000 deterministic moves preserve every discrete cube invariant', () {
    final moves = const CubeScrambler().generate(
      length: 1000,
      random: Random(39021),
    );
    var state = solved;
    final orientations = <CubeOrientation>{};
    for (final move in moves) {
      expect(
        state.cubies.where((cubie) => move.affects(cubie.position)),
        hasLength(9),
      );
      state = engine.apply(state, move);
      _expectInvariants(state, solved);
      orientations.addAll(state.cubies.map((cubie) => cubie.orientation));
    }
    expect(orientations, hasLength(24));
    expect(
      engine.applySequence(state, moves.reversed.map((move) => move.inverse)),
      solved,
    );
  });

  test(
    'state equality is independent of cubie list order and has matching hashes',
    () {
      final reordered = CubeState(solved.cubies.reversed);
      expect(reordered, solved);
      expect(reordered.hashCode, solved.hashCode);
      expect(CubeState.solved().hashCode, solved.hashCode);
      expect(() => solved.cubies.clear(), throwsUnsupportedError);
      expect(
        () => solved.cubies.first.worldStickers.clear(),
        throwsUnsupportedError,
      );
      expect(() => solved.cubieById('missing'), throwsArgumentError);
      expect(() => CubeState(solved.cubies.take(25)), throwsArgumentError);
      expect(
        () => CubeState(List.filled(26, solved.cubies.first)),
        throwsArgumentError,
      );
    },
  );

  test(
    'color-solved ignores a center axial spin while exact pose equality retains it',
    () {
      final center = solved.cubieById('cubie_0_1_0');
      final spun = CubeState([
        for (final cubie in solved.cubies)
          if (cubie == center)
            CubieState(
              definition: center.definition,
              position: center.position,
              orientation: center.orientation.rotated(CubeMove(CubeFace.up)),
            )
          else
            cubie,
      ]);
      expect(spun.isSolved, isTrue);
      expect(spun, isNot(solved));
    },
  );

  test(
    'orientation constructors reject reflections, nonintegral bases and shear',
    () {
      expect(
        () => CubeOrientation([1, 0, 0, 0, 1, 0, 0, 0, -1]),
        throwsArgumentError,
      );
      expect(
        () => CubeOrientation([1, 1, 0, 0, 1, 0, 0, 0, 1]),
        throwsArgumentError,
      );
      expect(
        () => CubeOrientation([2, 0, 0, 0, 1, 0, 0, 0, 1]),
        throwsArgumentError,
      );
      expect(() => CubeOrientation([1, 0, 0]), throwsArgumentError);
      final source = [1, 0, 0, 0, 1, 0, 0, 0, 1];
      final orientation = CubeOrientation(source);
      source[0] = -1;
      expect(orientation, const CubeOrientation.identity());
      expect(() => orientation.values[0] = 0, throwsUnsupportedError);
      expect(
        () => const CubeOrientation.identity().values.clear(),
        throwsUnsupportedError,
      );
    },
  );

  test('cubie rejects stickers pointing inside the cube', () {
    final corner = solved.cubieById('cubie_1_1_1');
    expect(
      () => CubieState(
        definition: corner.definition,
        position: GridPosition(-1, 1, 1),
        orientation: corner.orientation,
      ),
      throwsArgumentError,
    );
  });
}

void _expectInvariants(CubeState state, CubeState authored) {
  expect(state.cubies, hasLength(26));
  expect(state.cubies.map((cubie) => cubie.id).toSet(), hasLength(26));
  expect(state.cubies.map((cubie) => cubie.position).toSet(), hasLength(26));
  for (final cubie in state.cubies) {
    expect(cubie.position.isCore, isFalse);
    expect(CubeOrientation(cubie.orientation.values), cubie.orientation);
    expect(
      identical(cubie.definition, authored.cubieById(cubie.id).definition),
      isTrue,
    );
    if (cubie.definition.kind == CubieKind.center) {
      expect(cubie.position, cubie.definition.position);
    }
    for (final sticker in cubie.worldStickers.entries) {
      final face = sticker.key;
      final position = cubie.position;
      expect(
        position.x * face.normalX +
            position.y * face.normalY +
            position.z * face.normalZ,
        1,
      );
    }
  }
  for (final color in CubeColor.values) {
    expect(
      state.cubies
          .expand((cubie) => cubie.worldStickers.values)
          .where((value) => value == color),
      hasLength(9),
    );
  }
  for (final face in CubeFace.values) {
    expect(
      state.cubies.where((cubie) => cubie.worldStickers.containsKey(face)),
      hasLength(9),
    );
  }
}
