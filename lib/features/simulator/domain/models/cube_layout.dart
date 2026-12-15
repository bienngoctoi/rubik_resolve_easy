import 'cube_color.dart';
import 'cube_face.dart';
import 'cubie_definition.dart';
import 'grid_position.dart';

/// The prototype's authored solved layout, not a move engine or validator.
///
/// Each visible cubie is generated from the discrete grid. Phase 2 can keep
/// these stable identities while applying moves to a separate logical state.
final class CubeLayout {
  CubeLayout._(List<CubieDefinition> cubies)
    : cubies = List.unmodifiable(cubies);

  factory CubeLayout.solved() {
    final cubies = <CubieDefinition>[];
    for (var x = -1; x <= 1; x++) {
      for (var y = -1; y <= 1; y++) {
        for (var z = -1; z <= 1; z++) {
          final position = GridPosition(x, y, z);
          if (position.isCore) continue;

          final stickers = <CubeFace, CubeColor>{};
          for (final face in CubeFace.values) {
            if (x * face.normalX + y * face.normalY + z * face.normalZ == 1) {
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
}
