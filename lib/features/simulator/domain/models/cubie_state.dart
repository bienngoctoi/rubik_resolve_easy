import 'cube_color.dart';
import 'cube_face.dart';
import 'cube_orientation.dart';
import 'cubie_definition.dart';
import 'grid_position.dart';

/// An immutable pose of an authored cubie. Sticker colors stay attached to
/// local faces; world-facing stickers are derived from the exact orientation.
final class CubieState {
  CubieState({
    required this.definition,
    required this.position,
    required this.orientation,
  }) : worldStickers = _worldStickers(definition, orientation) {
    if (position.isCore ||
        worldStickers.keys.any(
          (face) =>
              position.x * face.normalX +
                  position.y * face.normalY +
                  position.z * face.normalZ !=
              1,
        )) {
      throw ArgumentError('Cubie stickers must face outwards at its position.');
    }
  }

  final CubieDefinition definition;
  final GridPosition position;
  final CubeOrientation orientation;
  final Map<CubeFace, CubeColor> worldStickers;

  String get id => definition.id;

  static Map<CubeFace, CubeColor> _worldStickers(
    CubieDefinition definition,
    CubeOrientation orientation,
  ) => Map.unmodifiable({
    for (final sticker in definition.stickers.entries)
      _worldFace(orientation, sticker.key): sticker.value,
  });

  static CubeFace _worldFace(CubeOrientation orientation, CubeFace localFace) {
    final normal = orientation.transform(
      GridPosition(localFace.normalX, localFace.normalY, localFace.normalZ),
    );
    return CubeFace.values.firstWhere(
      (face) =>
          face.normalX == normal.x &&
          face.normalY == normal.y &&
          face.normalZ == normal.z,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CubieState &&
      id == other.id &&
      position == other.position &&
      orientation == other.orientation &&
      definition.position == other.definition.position &&
      CubeFace.values.every(
        (face) => definition.stickers[face] == other.definition.stickers[face],
      );

  @override
  int get hashCode => Object.hash(
    id,
    position,
    orientation,
    definition.position,
    Object.hashAll(CubeFace.values.map((face) => definition.stickers[face])),
  );
}
