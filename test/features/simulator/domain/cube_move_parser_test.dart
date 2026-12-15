import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

void main() {
  const parser = CubeMoveParser();

  test(
    'formatter normalizes spacing and errors locate the first bad token',
    () {
      expect(
        parser.format(parser.parse("  F   R U R' U' F'  ")),
        "F R U R' U' F'",
      );
      expect(parser.format(parser.parse('')), isEmpty);
      for (final token in ['(R', 'Uw', 'R2R', ')3']) {
        final source = ' R  U2  $token F';
        expect(
          () => parser.parse(source),
          throwsA(
            isA<FormatException>()
                .having((error) => error.offset, 'offset', 8)
                .having((error) => error.source, 'source', source)
                .having((error) => error.message, 'message', contains(token)),
          ),
        );
      }
    },
  );

  test(
    'seeded scrambles replay from solved and exclude reducible axis runs',
    () {
      const scrambler = CubeScrambler();
      final solved = CubeState.solved();
      for (final length in [0, 1, 2, 20, 75, 1000]) {
        final scramble = scrambler.scramble(length: length, random: Random(97));
        expect(scramble.moves, hasLength(length));
        expect(
          scramble.moves,
          scrambler.generate(length: length, random: Random(97)),
        );
        expect(parser.parse(scramble.notation), scramble.moves);
        expect(
          const CubeEngine().applySequence(solved, scramble.moves),
          scramble.state,
        );
        expect(const CubeValidator().validate(scramble.state).errors, isEmpty);
        expect(() => scramble.moves.clear(), throwsUnsupportedError);
        for (var index = 2; index < length; index++) {
          final recent = scramble.moves.sublist(index - 2, index + 1);
          expect(
            recent.map((move) => move.axis).toSet().length,
            greaterThan(1),
          );
        }
      }
      expect(solved, CubeState.solved());
      expect(() => scrambler.scramble(length: -1), throwsRangeError);
    },
  );

  test('parses all 18 standard moves and round trips exact notation', () {
    const notation = "U U' U2 D D' D2 L L' L2 R R' R2 F F' F2 B B' B2";
    final moves = parser.parse(notation);
    expect(moves, hasLength(18));
    expect(moves.map((move) => move.notation).join(' '), notation);
    expect(moves.map((move) => move.toString()).join(' '), notation);
    expect(moves.toSet(), hasLength(18));
    expect(parser.parse(" \n R\tU2\r\n F'  ").map((move) => move.notation), [
      'R',
      'U2',
      "F'",
    ]);
    expect(parser.parse('  '), isEmpty);
    expect(() => moves.clear(), throwsUnsupportedError);
  });

  test(
    'rejects unsupported or malformed notation instead of silently dropping tokens',
    () {
      for (final invalid in [
        'r',
        'Rw',
        'M',
        'x',
        'R3',
        'U0',
        "F2'",
        "B''",
        'R,U',
        'RU',
        'U’',
        'F 4',
      ]) {
        expect(
          () => parser.parse(invalid),
          throwsFormatException,
          reason: invalid,
        );
      }
    },
  );

  test(
    'move axis and signed radians agree with outside-view clockwise notation',
    () {
      final expected = {
        CubeFace.up: (1, -1),
        CubeFace.down: (1, 1),
        CubeFace.left: (0, 1),
        CubeFace.right: (0, -1),
        CubeFace.front: (2, -1),
        CubeFace.back: (2, 1),
      };
      for (final entry in expected.entries) {
        final (axis, direction) = entry.value;
        final quarter = CubeMove(entry.key);
        final double = CubeMove(entry.key, 2);
        final prime = CubeMove(entry.key, 3);
        expect(quarter.axis, axis);
        expect(quarter.signedQuarterTurns, direction);
        expect(prime.signedQuarterTurns, -direction);
        expect(double.signedQuarterTurns, 2 * direction);
        expect(quarter.radians, closeTo(direction * pi / 2, 1e-12));
        expect(double.radians, closeTo(direction * pi, 1e-12));
        expect(prime.radians, closeTo(-direction * pi / 2, 1e-12));
        expect(quarter.inverse, prime);
        expect(prime.inverse, quarter);
        expect(double.inverse, double);
        expect(quarter, CubeMove(entry.key));
        expect(quarter.hashCode, CubeMove(entry.key).hashCode);
      }
      expect(() => CubeMove(CubeFace.front, 0), throwsRangeError);
      expect(() => CubeMove(CubeFace.front, 4), throwsRangeError);
    },
  );

  test(
    'scrambles are reproducible valid moves without consecutive repeated faces',
    () {
      const scrambler = CubeScrambler();
      final moves = scrambler.generate(length: 200, random: Random(92));
      expect(moves, scrambler.generate(length: 200, random: Random(92)));
      expect(moves, hasLength(200));
      for (var i = 1; i < moves.length; i++) {
        expect(moves[i].face, isNot(moves[i - 1].face));
      }
      expect(moves.map((move) => move.face).toSet(), CubeFace.values.toSet());
      expect(moves.map((move) => move.turns).toSet(), {1, 2, 3});
      final solved = CubeState.solved();
      final scrambled = const CubeEngine().applySequence(solved, moves);
      expect(scrambled.isSolved, isFalse);
      expect(
        const CubeEngine().applySequence(
          scrambled,
          moves.reversed.map((move) => move.inverse),
        ),
        solved,
      );
      expect(scrambler.generate(), hasLength(20));
      expect(scrambler.generate(length: 0), isEmpty);
      expect(() => scrambler.generate(length: -1), throwsRangeError);
      expect(() => moves.clear(), throwsUnsupportedError);
    },
  );
}
