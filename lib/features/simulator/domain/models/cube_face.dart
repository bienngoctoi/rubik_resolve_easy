import 'cube_color.dart';

/// Right-handed cube coordinates: +X right, +Y up, +Z front.
enum CubeFace {
  up(0, 1, 0, CubeColor.white),
  down(0, -1, 0, CubeColor.yellow),
  right(1, 0, 0, CubeColor.red),
  left(-1, 0, 0, CubeColor.orange),
  front(0, 0, 1, CubeColor.green),
  back(0, 0, -1, CubeColor.blue);

  const CubeFace(this.normalX, this.normalY, this.normalZ, this.solvedColor);

  final int normalX;
  final int normalY;
  final int normalZ;
  final CubeColor solvedColor;
}
