import 'dart:math' as math;

import 'cube_face.dart';
import 'grid_position.dart';

/// A standard outer-layer move, clockwise when looking at that face from
/// outside the cube. Three clockwise quarter turns are written as a prime.
final class CubeMove {
  CubeMove(this.face, [this.turns = 1]) {
    if (turns < 1 || turns > 3) {
      throw RangeError.range(turns, 1, 3, 'turns');
    }
  }

  final CubeFace face;
  final int turns;

  int get axis => face.normalX != 0 ? 0 : (face.normalY != 0 ? 1 : 2);

  int get _normalSign => face.normalX + face.normalY + face.normalZ;

  /// Right-hand rotation around the positive world axis. CW is negative
  /// around the outward normal; a prime takes the shorter, opposite arc.
  int get signedQuarterTurns => -_normalSign * (turns == 3 ? -1 : turns);

  double get radians => signedQuarterTurns * math.pi / 2;

  CubeMove get inverse => CubeMove(face, turns == 2 ? 2 : 4 - turns);

  bool affects(GridPosition position) =>
      position.x * face.normalX +
          position.y * face.normalY +
          position.z * face.normalZ ==
      1;

  String get notation {
    final letter = switch (face) {
      CubeFace.up => 'U',
      CubeFace.down => 'D',
      CubeFace.left => 'L',
      CubeFace.right => 'R',
      CubeFace.front => 'F',
      CubeFace.back => 'B',
    };
    return '$letter${turns == 1 ? '' : (turns == 2 ? '2' : "'")}';
  }

  @override
  bool operator ==(Object other) =>
      other is CubeMove && face == other.face && turns == other.turns;

  @override
  int get hashCode => Object.hash(face, turns);

  @override
  String toString() => notation;
}
