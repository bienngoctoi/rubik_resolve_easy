/// An exact cubie coordinate; floating-point render transforms are separate.
final class GridPosition {
  GridPosition(this.x, this.y, this.z) {
    if (x < -1 || x > 1 || y < -1 || y > 1 || z < -1 || z > 1) {
      throw RangeError('Cubie coordinates must each be between -1 and 1.');
    }
  }

  final int x;
  final int y;
  final int z;

  String get id => '${x}_${y}_$z';
  bool get isCore => x == 0 && y == 0 && z == 0;

  @override
  bool operator ==(Object other) =>
      other is GridPosition && x == other.x && y == other.y && z == other.z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'GridPosition($x, $y, $z)';
}
