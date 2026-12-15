import 'cube_color.dart';
import 'cube_face.dart';
import 'cubie_definition.dart';
import 'grid_position.dart';

final class CubeLayout {
  CubeLayout._(List<CubieDefinition> cubies)
    : cubies = List.unmodifiable(cubies);

  factory CubeLayout.solved() => _solved;

  static final _solved = _buildSolved();

  static CubeLayout _buildSolved() {
    final cubies = <CubieDefinition>[];
    for (var x = -1; x <= 1; x++) {
      for (var y = -1; y <= 1; y++) {
        for (var z = -1; z <= 1; z++) {
          final position = GridPosition(x, y, z);
          if (position.isCore) continue;

          final stickers = <CubeFace, CubeColor>{};
          for (final face in CubeFace.values) {
            if (face.contains(position)) {
              stickers[face] = face.solvedColor;
            }
          }
          cubies.add(
            CubieDefinition(
              id: 'cubie_${position.id}',
              position: position,
              stickers: stickers,
            ),
          );
        }
      }
    }
    return CubeLayout._(cubies);
  }

  final List<CubieDefinition> cubies;
  late final Map<String, CubieDefinition> byId = Map.unmodifiable({
    for (final cubie in cubies) cubie.id: cubie,
  });
}
