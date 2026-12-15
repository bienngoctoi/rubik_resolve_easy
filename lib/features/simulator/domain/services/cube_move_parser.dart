import '../models/cube_face.dart';
import '../models/cube_move.dart';

/// Strict standard outer-face notation. Algorithms and future solutions can
/// share this parser; unsupported wide/slice/whole-cube moves are rejected.
final class CubeMoveParser {
  const CubeMoveParser();

  static final _tokens = RegExp(r'\S+');
  static final _moves = {
    for (final face in CubeFace.values)
      for (var turns = 1; turns <= 3; turns++)
        CubeMove(face, turns).notation: CubeMove(face, turns),
  };

  List<CubeMove> parse(String notation) {
    final moves = <CubeMove>[];
    for (final match in _tokens.allMatches(notation)) {
      final token = match[0]!;
      final move = _moves[token];
      if (move == null) {
        throw FormatException(
          "Invalid move '$token'. Expected U, D, L, R, F or B with optional ' or 2.",
          notation,
          match.start,
        );
      }
      moves.add(move);
    }
    return List.unmodifiable(moves);
  }

  String format(Iterable<CubeMove> moves) =>
      moves.map((move) => move.notation).join(' ');
}
