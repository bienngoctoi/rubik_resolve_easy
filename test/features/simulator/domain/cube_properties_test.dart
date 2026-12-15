import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

void main() {
  const engine = CubeEngine();
  const validator = CubeValidator();
  final solved = CubeState.solved();
  final moves = [
    for (final face in CubeFace.values)
      for (var turns = 1; turns <= 3; turns++) CubeMove(face, turns),
  ];

  test('all pairs commute exactly when their axes are parallel', () {
    for (final first in moves) {
      for (final second in moves) {
        final forward = engine.applySequence(solved, [first, second]);
        final reverse = engine.applySequence(solved, [second, first]);
        expect(
          forward == reverse,
          first.axis == second.axis,
          reason: '$first $second',
        );
      }
    }
  });

  test('128 seeded walks validate every prefix and reverse exactly', () {
    for (var seed = 0; seed < 128; seed++) {
      final random = Random(seed);
      final sequence = List.generate(
        1 + random.nextInt(100),
        (_) => moves[random.nextInt(moves.length)],
      );
      var state = solved;
      for (final (index, move) in sequence.indexed) {
        state = engine.apply(state, move);
        expect(
          validator.validate(state).errors,
          isEmpty,
          reason: 'Seed $seed at move $index ($move)',
        );
      }
      final inverse = engine.inverseSequence(sequence);
      expect(
        inverse,
        orderedEquals(sequence.reversed.map((move) => move.inverse)),
      );
      expect(
        engine.applySequence(state, inverse),
        solved,
        reason: 'Seed $seed',
      );
      expect(() => inverse.clear(), throwsUnsupportedError);
    }
  });
}
