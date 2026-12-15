import '../models/cube_move.dart';
import '../models/cube_orientation.dart';
import '../models/cube_state.dart';
import '../models/cubie_state.dart';

/// Pure, deterministic outer-layer moves with exact integer coordinates.
final class CubeEngine {
  const CubeEngine();

  CubeState apply(CubeState state, CubeMove move) {
    final rotation = CubeOrientation.forMove(move);
    return CubeState(
      state.cubies.map(
        (cubie) => move.affects(cubie.position)
            ? CubieState(
                definition: cubie.definition,
                position: rotation.transform(cubie.position),
                orientation: rotation.multiply(cubie.orientation),
              )
            : cubie,
      ),
    );
  }

  CubeState applySequence(CubeState state, Iterable<CubeMove> moves) {
    var result = state;
    for (final move in moves) {
      result = apply(result, move);
    }
    return result;
  }

  List<CubeMove> inverseSequence(Iterable<CubeMove> moves) =>
      List.unmodifiable(moves.toList().reversed.map((move) => move.inverse));
}
