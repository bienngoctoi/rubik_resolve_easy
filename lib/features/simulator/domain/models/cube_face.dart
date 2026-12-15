import 'cube_color.dart';
import 'grid_position.dart';

/// Right-handed cube coordinates: +X right, +Y up, +Z front.
enum CubeFace {
  up('U', 0, 1, 0, CubeColor.white),
  down('D', 0, -1, 0, CubeColor.yellow),
  right('R', 1, 0, 0, CubeColor.red),
  left('L', -1, 0, 0, CubeColor.orange),
  front('F', 0, 0, 1, CubeColor.green),
  back('B', 0, 0, -1, CubeColor.blue);

  const CubeFace(
    this.letter,
    this.normalX,
    this.normalY,
    this.normalZ,
    this.solvedColor,
  );

  final String letter;
  final int normalX;
  final int normalY;
  final int normalZ;
  final CubeColor solvedColor;

  int get axis => normalX != 0 ? 0 : (normalY != 0 ? 1 : 2);

  bool contains(GridPosition position) =>
      position.x * normalX + position.y * normalY + position.z * normalZ == 1;
}
