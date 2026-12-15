import 'cube_color.dart';
import 'cube_face.dart';
import 'grid_position.dart';

enum CubieKind { corner, edge, center }

/// The identity and authored stickers of a cubie, independent of its mesh.
final class CubieDefinition {
  CubieDefinition({
    required this.id,
    required this.position,
    required Map<CubeFace, CubeColor> stickers,
  }) : stickers = Map.unmodifiable(stickers) {
    if (position.isCore || stickers.isEmpty || stickers.length > 3) {
      throw ArgumentError('A visible cubie must have one to three stickers.');
    }
  }

  /// Stable across future layer moves; never derive it from an animated pose.
  final String id;
  final GridPosition position;
  final Map<CubeFace, CubeColor> stickers;

  CubieKind get kind => switch (stickers.length) {
    1 => CubieKind.center,
    2 => CubieKind.edge,
    _ => CubieKind.corner,
  };
}
