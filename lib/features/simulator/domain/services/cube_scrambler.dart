import 'dart:math';

import '../models/cube_face.dart';
import '../models/cube_move.dart';

/// Valid random face turns for simulator practice, not an official uniformly
/// sampled competition scramble generator.
final class CubeScrambler {
  const CubeScrambler();

  List<CubeMove> generate({int length = 20, Random? random}) {
    if (length < 0) throw RangeError.value(length, 'length');
    final source = random ?? Random();
    final result = <CubeMove>[];
    for (var i = 0; i < length; i++) {
      final faces = CubeFace.values
          .where((face) => result.isEmpty || face != result.last.face)
          .toList();
      result.add(
        CubeMove(faces[source.nextInt(faces.length)], source.nextInt(3) + 1),
      );
    }
    return List.unmodifiable(result);
  }
}
