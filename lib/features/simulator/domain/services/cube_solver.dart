import '../models/cube_face.dart';
import '../models/cube_move.dart';
import 'cube_validator.dart';

abstract interface class CubeSolver {
  Future<List<CubeMove>> solve(ValidatedCube cube);
}

extension SolverFacelets on ValidatedCube {
  static final _labels = {
    for (final face in CubeFace.values) face.solvedColor: face.letter,
  };

  String toFacelets() {
    final facelets = List<String>.filled(54, '');
    for (final cubie in state.cubies) {
      final position = cubie.position;
      for (final sticker in cubie.worldStickers.entries) {
        final (row, column) = switch (sticker.key) {
          CubeFace.up => (1 + position.z, 1 + position.x),
          CubeFace.right => (1 - position.y, 1 - position.z),
          CubeFace.front => (1 - position.y, 1 + position.x),
          CubeFace.down => (1 - position.z, 1 + position.x),
          CubeFace.left => (1 - position.y, 1 + position.z),
          CubeFace.back => (1 - position.y, 1 - position.x),
        };
        final block = 'URFDLB'.indexOf(sticker.key.letter);
        facelets[9 * block + 3 * row + column] = _labels[sticker.value]!;
      }
    }
    return facelets.join();
  }
}
