import '../models/cube_face.dart';
import '../models/cube_move.dart';

/// Strict standard outer-face notation. Algorithms and future solutions can
/// share this parser; unsupported wide/slice/whole-cube moves are rejected.
final class CubeMoveParser {
  const CubeMoveParser();

  List<CubeMove> parse(String notation) {
    if (notation.trim().isEmpty) return const [];
    return List.unmodifiable(
      notation.trim().split(RegExp(r'\s+')).map((token) {
        if (!RegExp(r"^[UDLRFB](2|')?$").hasMatch(token)) {
          throw FormatException('Invalid cube move: $token', notation);
        }
        final face = switch (token[0]) {
          'U' => CubeFace.up,
          'D' => CubeFace.down,
          'L' => CubeFace.left,
          'R' => CubeFace.right,
          'F' => CubeFace.front,
          _ => CubeFace.back,
        };
        final turns = token.length == 1 ? 1 : (token[1] == '2' ? 2 : 3);
        return CubeMove(face, turns);
      }),
    );
  }
}
