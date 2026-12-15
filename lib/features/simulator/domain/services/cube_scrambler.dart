import 'dart:math';

import '../models/cube_face.dart';
import '../models/cube_move.dart';
import '../models/cube_state.dart';
import 'cube_engine.dart';
import 'cube_move_parser.dart';
import 'cube_validator.dart';

final class CubeScramble {
  const CubeScramble._(this.moves, this.state);

  final List<CubeMove> moves;
  final CubeState state;
  String get notation => const CubeMoveParser().format(moves);
}

/// Valid random face turns for simulator practice, not an official uniformly
/// sampled competition scramble generator.
final class CubeScrambler {
  const CubeScrambler();

  CubeScramble scramble({int length = 20, Random? random}) {
    final moves = generate(length: length, random: random);
    final state = const CubeEngine().applySequence(CubeState.solved(), moves);
    const CubeValidator().requireValid(state);
    return CubeScramble._(moves, state);
  }

  List<CubeMove> generate({int length = 20, Random? random}) {
    if (length < 0) throw RangeError.value(length, 'length');
    final source = random ?? Random();
    final result = <CubeMove>[];
    while (result.length < length) {
      final last = result.lastOrNull;
      final repeatedAxis =
          result.length >= 2 && result[result.length - 2].axis == last!.axis;
      final faces = CubeFace.values
          .where(
            (face) =>
                face != last?.face && (!repeatedAxis || face.axis != last.axis),
          )
          .toList();
      result.add(
        CubeMove(faces[source.nextInt(faces.length)], source.nextInt(3) + 1),
      );
    }
    return List.unmodifiable(result);
  }
}
