import 'cube_layout.dart';
import 'cube_orientation.dart';
import 'cubie_state.dart';

/// Complete discrete pose of the 26 visible cubies. This is the source of
/// truth; render transforms never feed floating-point poses back into it.
final class CubeState {
  factory CubeState(Iterable<CubieState> cubies) {
    final list = List<CubieState>.unmodifiable(cubies);
    final byId = {for (final cubie in list) cubie.id: cubie};
    if (list.length != 26 ||
        byId.length != 26 ||
        list.map((cubie) => cubie.position).toSet().length != 26) {
      throw ArgumentError('A cube needs 26 unique cubies and grid positions.');
    }
    return CubeState._(list, Map.unmodifiable(byId));
  }

  factory CubeState.solved() => CubeState(
    CubeLayout.solved().cubies.map(
      (definition) => CubieState(
        definition: definition,
        position: definition.position,
        orientation: const CubeOrientation.identity(),
      ),
    ),
  );

  const CubeState._(this.cubies, this._byId);

  final List<CubieState> cubies;
  final Map<String, CubieState> _byId;

  CubieState cubieById(String id) {
    final cubie = _byId[id];
    if (cubie == null) throw ArgumentError.value(id, 'id', 'Unknown cubie.');
    return cubie;
  }

  /// Standard color-solved state. A center's rotation about its own axis is
  /// invisible on an ordinary cube, although exact pose equality retains it.
  bool get isSolved => cubies.every(
    (cubie) => cubie.worldStickers.entries.every(
      (sticker) =>
          sticker.value == sticker.key.solvedColor &&
          cubie.position.x * sticker.key.normalX +
                  cubie.position.y * sticker.key.normalY +
                  cubie.position.z * sticker.key.normalZ ==
              1,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is CubeState &&
      cubies.every((cubie) => cubie == other._byId[cubie.id]);

  @override
  int get hashCode {
    final ids = _byId.keys.toList()..sort();
    return Object.hashAll(ids.map((id) => _byId[id]));
  }
}
