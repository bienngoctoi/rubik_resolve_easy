import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_solver.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

const _faceOrder = 'URFDLB';
const _solved = 'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';
const _clockwiseStrips = {
  'U': ['F123', 'L123', 'B123', 'R123'],
  'R': ['U369', 'B741', 'D369', 'F369'],
  'F': ['U789', 'R147', 'D321', 'L963'],
  'D': ['F789', 'R789', 'B789', 'L789'],
  'L': ['U147', 'F147', 'D147', 'B963'],
  'B': ['U123', 'L741', 'D987', 'R369'],
};

String _turnClockwise(String before, String face) {
  final after = before.split('');
  final start = 9 * _faceOrder.indexOf(face);
  const sources = [6, 3, 0, 7, 4, 1, 8, 5, 2];
  for (var index = 0; index < 9; index++) {
    after[start + index] = before[start + sources[index]];
  }

  int offset(String strip, int digit) =>
      9 * _faceOrder.indexOf(strip[0]) + int.parse(strip[digit]) - 1;

  final strips = _clockwiseStrips[face]!;
  for (var index = 0; index < 4; index++) {
    final source = strips[index];
    final target = strips[(index + 1) % 4];
    for (var digit = 1; digit <= 3; digit++) {
      after[offset(target, digit)] = before[offset(source, digit)];
    }
  }
  return after.join();
}

void main() {
  const validator = CubeValidator();
  const engine = CubeEngine();
  const parser = CubeMoveParser();
  final solved = CubeState.solved();

  test('facelets use outside-view URFDLB order for the solved cube', () {
    expect(validator.requireValid(solved).toFacelets(), _solved);
  });

  test('the R U commutator matches a known 54-sticker configuration', () {
    final state = engine.applySequence(solved, parser.parse("R U R' U'"));
    const expected =
        'UULUUFUUF'
        'RRUBRRURR'
        'FFDFFUFFF'
        'DDRDDDDDD'
        'BLLLLLLLL'
        'BRRBBBBBB';
    expect(validator.requireValid(state).toFacelets(), expected);
    final reversed = CubeState(state.cubies.reversed);
    expect(validator.requireValid(reversed).toFacelets(), expected);
  });

  const setup = 'R U F B D L F U R D B L';
  final mixed = engine.applySequence(solved, parser.parse(setup));
  final facelets = setup.split(' ').fold(_solved, _turnClockwise);
  for (final face in _faceOrder.split('')) {
    for (final (suffix, turns) in [('', 1), ('2', 2), ("'", 3)]) {
      final notation = '$face$suffix';
      test('$notation matches independent facelet cycles on a mixed cube', () {
        var expected = facelets;
        for (var turn = 0; turn < turns; turn++) {
          expected = _turnClockwise(expected, face);
        }
        final state = engine.apply(mixed, parser.parse(notation).single);
        expect(validator.requireValid(state).toFacelets(), expected);
      });
    }
  }
}
