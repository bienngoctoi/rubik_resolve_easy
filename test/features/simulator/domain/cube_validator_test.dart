import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_color.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_orientation.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_definition.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

void main() {
  const validator = CubeValidator();
  final solved = CubeState.solved();
  final up = solved.cubieById('cubie_0_1_0');
  final down = solved.cubieById('cubie_0_-1_0');
  final upFront = solved.cubieById('cubie_0_1_1');
  final upRight = solved.cubieById('cubie_1_1_0');
  final downBack = solved.cubieById('cubie_0_-1_-1');
  final upRightFront = solved.cubieById('cubie_1_1_1');
  final upFrontLeft = solved.cubieById('cubie_-1_1_1');
  final clockwiseUp = CubeOrientation([0, 0, -1, 0, 1, 0, 1, 0, 0]);
  final inverseUp = CubeOrientation([0, 0, 1, 0, 1, 0, -1, 0, 0]);

  List<CubieState> replace(Map<CubieState, CubieState> changes) => [
    for (final cubie in solved.cubies) changes[cubie] ?? cubie,
  ];

  void expectInvalid(
    Map<CubieState, CubieState> changes,
    CubeValidationError error,
  ) {
    final result = validator.validate(CubeState(replace(changes)));
    expect(result.isValid, isFalse);
    expect(result.errors, contains(error));
  }

  test('solved and legally scrambled cubes validate in any cubie order', () {
    final moves = const CubeMoveParser().parse("R U D2 B' L F2 U B F' D");
    final scramble = const CubeEngine().applySequence(solved, moves);
    for (final state in [solved, scramble]) {
      expect(validator.validate(state).isValid, isTrue);
      expect(validator.validateCubies(state.cubies.reversed).errors, isEmpty);
    }
  });

  test('missing corner is reported before CubeState construction', () {
    final result = validator.validateCubies(
      solved.cubies.where((cubie) => cubie != upRightFront),
    );
    expect(result.isValid, isFalse);
    expect(
      result.errors,
      containsAll([
        CubeValidationError.invalidCubieCount,
        CubeValidationError.invalidPieceCount,
        CubeValidationError.missingCorner,
      ]),
    );
    expect(() => result.errors.clear(), throwsUnsupportedError);
  });

  test('duplicate edge in a distinct slot also leaves an edge missing', () {
    final result = validator.validateCubies(
      replace({upFront: _rotate(upRight, clockwiseUp)}),
    );
    expect(
      result.errors,
      containsAll([
        CubeValidationError.duplicateIdentity,
        CubeValidationError.duplicateEdge,
        CubeValidationError.missingEdge,
      ]),
    );
    expect(
      result.errors,
      isNot(contains(CubeValidationError.duplicatePosition)),
    );
  });

  test('duplicate corner is detected independently of occupied slots', () {
    final result = validator.validateCubies(
      replace({upFrontLeft: _rotate(upRightFront, clockwiseUp)}),
    );
    expect(
      result.errors,
      containsAll([
        CubeValidationError.duplicateCorner,
        CubeValidationError.missingCorner,
      ]),
    );
  });

  test('two distinct pieces cannot share a position', () {
    final result = validator.validateCubies(
      replace({upRight: _rotate(upRight, clockwiseUp)}),
    );
    expect(result.errors, contains(CubeValidationError.duplicatePosition));
    expect(
      result.errors,
      isNot(contains(CubeValidationError.duplicateIdentity)),
    );
  });

  test('an unknown ID fails even with the correct stickers and pose', () {
    expectInvalid({
      upFront: _redefine(upFront, id: 'unknown'),
    }, CubeValidationError.invalidIdentity);
  });

  test('the declared home position must rotate into the occupied slot', () {
    final inconsistent = CubieState(
      definition: CubieDefinition(
        id: upFront.id,
        position: upRight.position,
        stickers: upFront.definition.stickers,
      ),
      position: upFront.position,
      orientation: upFront.orientation,
    );
    final result = validator.validateCubies(replace({upFront: inconsistent}));
    expect(
      result.errors,
      containsAll([
        CubeValidationError.invalidIdentity,
        CubeValidationError.invalidOrientation,
      ]),
    );
  });

  test('a missing sticker cannot masquerade as a solved edge', () {
    final damaged = CubeState(
      replace({
        upFront: _redefine(upFront, stickers: {CubeFace.up: CubeColor.white}),
      }),
    );
    expect(damaged.isSolved, isFalse);
    expect(
      validator.validate(damaged).errors,
      containsAll([
        CubeValidationError.invalidStickerCount,
        CubeValidationError.invalidColorCount,
      ]),
    );
  });

  test('a wrong color count fails even with 54 stickers', () {
    final result = validator.validateCubies(
      replace({
        upFront: _redefine(
          upFront,
          stickers: {
            CubeFace.up: CubeColor.white,
            CubeFace.front: CubeColor.red,
          },
        ),
      }),
    );
    expect(
      result.errors,
      containsAll([
        CubeValidationError.invalidColorCount,
        CubeValidationError.duplicateEdge,
        CubeValidationError.missingEdge,
      ]),
    );
    expect(
      result.errors,
      isNot(contains(CubeValidationError.duplicateIdentity)),
    );
  });

  test('opposite colors on an edge fail with nine stickers per color', () {
    final state = CubeState(
      replace({
        upFront: _redefine(
          upFront,
          stickers: {
            CubeFace.up: CubeColor.white,
            CubeFace.front: CubeColor.yellow,
          },
        ),
        downBack: _redefine(
          downBack,
          stickers: {
            CubeFace.down: CubeColor.green,
            CubeFace.back: CubeColor.blue,
          },
        ),
      }),
    );
    final errors = validator.validate(state).errors;
    expect(errors, contains(CubeValidationError.invalidStickerCombination));
    expect(errors, isNot(contains(CubeValidationError.invalidColorCount)));
  });

  test('mirroring a corner preserves its color set but breaks handedness', () {
    expectInvalid({
      upRightFront: _redefine(
        upRightFront,
        stickers: {
          CubeFace.up: CubeColor.white,
          CubeFace.front: CubeColor.red,
          CubeFace.right: CubeColor.green,
        },
      ),
    }, CubeValidationError.invalidStickerCombination);
  });

  test('one flipped edge fails and two flipped edges are reachable', () {
    final flipFront = CubeOrientation([-1, 0, 0, 0, 0, 1, 0, 1, 0]);
    final flipRight = CubeOrientation([0, 1, 0, 1, 0, 0, 0, 0, -1]);
    final changes = {upFront: _rotate(upFront, flipFront)};
    expectInvalid(changes, CubeValidationError.invalidEdgeOrientation);
    changes[upRight] = _rotate(upRight, flipRight);
    expect(validator.validateCubies(replace(changes)).errors, isEmpty);
  });

  test('a lone twist fails and opposite corner twists are reachable', () {
    final twistRight = CubeOrientation([0, 1, 0, 0, 0, 1, 1, 0, 0]);
    final twistLeft = CubeOrientation([0, -1, 0, 0, 0, 1, -1, 0, 0]);
    final changes = {upRightFront: _rotate(upRightFront, twistRight)};
    expectInvalid(changes, CubeValidationError.invalidCornerOrientation);
    changes[upFrontLeft] = _rotate(upFrontLeft, twistLeft);
    expect(validator.validateCubies(replace(changes)).errors, isEmpty);
  });

  test('edge and corner swaps must have matching permutation parity', () {
    final edges = {
      upRight: _rotate(upRight, clockwiseUp),
      upFront: _rotate(upFront, inverseUp),
    };
    final corners = {
      upRightFront: _rotate(upRightFront, clockwiseUp),
      upFrontLeft: _rotate(upFrontLeft, inverseUp),
    };
    expectInvalid(edges, CubeValidationError.invalidPermutationParity);
    expectInvalid(corners, CubeValidationError.invalidPermutationParity);
    final both = {...edges, ...corners};
    expectInvalid(both, CubeValidationError.invalidCenterOrientation);
    both[up] = _rotate(up, clockwiseUp);
    expect(validator.validateCubies(replace(both)).errors, isEmpty);
  });

  test('opposite centers cannot trade places', () {
    final halfTurn = CubeOrientation([1, 0, 0, 0, -1, 0, 0, 0, -1]);
    expectInvalid({
      up: _rotate(up, halfTurn),
      down: _rotate(down, halfTurn),
    }, CubeValidationError.invalidCenterConfiguration);
  });

  test('exact center parity distinguishes color-solved poses', () {
    final spun = {up: _rotate(up, clockwiseUp)};
    expect(CubeState(replace(spun)).isSolved, isTrue);
    expectInvalid(spun, CubeValidationError.invalidCenterOrientation);
    spun[down] = _rotate(down, inverseUp);
    expect(validator.validateCubies(replace(spun)).errors, isEmpty);
    final halfTurn = CubeOrientation([-1, 0, 0, 0, 1, 0, 0, 0, -1]);
    final halfSpun = replace({up: _rotate(up, halfTurn)});
    expect(validator.validateCubies(halfSpun).errors, isEmpty);
  });
}

CubieState _rotate(CubieState cubie, CubeOrientation orientation) => CubieState(
  definition: cubie.definition,
  position: orientation.transform(cubie.position),
  orientation: orientation,
);

CubieState _redefine(
  CubieState cubie, {
  String? id,
  Map<CubeFace, CubeColor>? stickers,
}) => CubieState(
  definition: CubieDefinition(
    id: id ?? cubie.id,
    position: cubie.definition.position,
    stickers: stickers ?? cubie.definition.stickers,
  ),
  position: cubie.position,
  orientation: cubie.orientation,
);
