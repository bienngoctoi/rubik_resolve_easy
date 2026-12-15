import 'cube_move.dart';
import 'grid_position.dart';

/// An exact proper cube rotation, in row-major order. Columns are the cubie's
/// local X/Y/Z basis expressed in world coordinates. No Euler angles or
/// floating-point values enter the logical state.
final class CubeOrientation {
  const CubeOrientation.identity() : values = const [1, 0, 0, 0, 1, 0, 0, 0, 1];

  factory CubeOrientation(Iterable<int> values) {
    final entries = List<int>.unmodifiable(values);
    if (!_isProperRotation(entries)) {
      throw ArgumentError.value(
        values,
        'values',
        'Expected a proper cube rotation.',
      );
    }
    return CubeOrientation._(entries);
  }

  const CubeOrientation._(this.values);

  final List<int> values;

  GridPosition transform(GridPosition vector) => GridPosition(
    values[0] * vector.x + values[1] * vector.y + values[2] * vector.z,
    values[3] * vector.x + values[4] * vector.y + values[5] * vector.z,
    values[6] * vector.x + values[7] * vector.y + values[8] * vector.z,
  );

  /// World-space turns pre-multiply the existing local-to-world basis.
  CubeOrientation rotated(CubeMove move) {
    final steps = move.signedQuarterTurns;
    final sign = steps.sign;
    final rotation = switch (move.axis) {
      0 => [1, 0, 0, 0, 0, -sign, 0, sign, 0],
      1 => [0, 0, sign, 0, 1, 0, -sign, 0, 0],
      _ => [0, -sign, 0, sign, 0, 0, 0, 0, 1],
    };
    var result = values;
    for (var turn = 0; turn < steps.abs(); turn++) {
      result = List<int>.generate(9, (index) {
        final row = index ~/ 3;
        final column = index % 3;
        var value = 0;
        for (var k = 0; k < 3; k++) {
          value += rotation[row * 3 + k] * result[k * 3 + column];
        }
        return value;
      });
    }
    return CubeOrientation._(List.unmodifiable(result));
  }

  static bool _isProperRotation(List<int> m) {
    if (m.length != 9 || m.any((value) => value < -1 || value > 1)) {
      return false;
    }
    for (var i = 0; i < 3; i++) {
      var rowLength = 0;
      var columnLength = 0;
      for (var k = 0; k < 3; k++) {
        rowLength += m[i * 3 + k].abs();
        columnLength += m[k * 3 + i].abs();
      }
      if (rowLength != 1 || columnLength != 1) return false;
    }
    final determinant =
        m[0] * (m[4] * m[8] - m[5] * m[7]) -
        m[1] * (m[3] * m[8] - m[5] * m[6]) +
        m[2] * (m[3] * m[7] - m[4] * m[6]);
    return determinant == 1;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CubeOrientation) return false;
    for (var i = 0; i < 9; i++) {
      if (values[i] != other.values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(values);

  @override
  String toString() => 'CubeOrientation($values)';
}
