import '../models/cube_color.dart';
import '../models/cube_face.dart';
import '../models/cube_layout.dart';
import '../models/cube_state.dart';
import '../models/cubie_definition.dart';
import '../models/cubie_state.dart';
import '../models/grid_position.dart';

enum CubeValidationError {
  invalidCubieCount,
  invalidPieceCount,
  duplicateIdentity,
  duplicatePosition,
  invalidIdentity,
  invalidStickerCount,
  invalidStickerCombination,
  invalidColorCount,
  invalidCenterConfiguration,
  duplicateEdge,
  missingEdge,
  duplicateCorner,
  missingCorner,
  invalidOrientation,
  invalidEdgeOrientation,
  invalidCornerOrientation,
  invalidPermutationParity,
  invalidCenterOrientation,
}

final class CubeValidationResult {
  CubeValidationResult._(Set<CubeValidationError> errors)
    : errors = Set.unmodifiable(errors);

  final Set<CubeValidationError> errors;
  bool get isValid => errors.isEmpty;
}

final class ValidatedCube {
  const ValidatedCube._(this.state);

  final CubeState state;
}

final class CubeValidator {
  const CubeValidator();

  static final _definitions = CubeLayout.solved().cubies;
  static final _byId = CubeLayout.solved().byId;
  static final _byPosition = {
    for (final piece in _definitions) piece.position: piece,
  };
  static final _byColors = {
    for (final piece in _definitions) _colorMask(piece): piece,
  };

  static int _colorMask(CubieDefinition piece) =>
      piece.stickers.values.fold(0, (mask, color) => mask | (1 << color.index));

  ValidatedCube requireValid(CubeState state) {
    final result = validate(state);
    if (!result.isValid) {
      throw ArgumentError('Invalid cube: ${result.errors.join(', ')}');
    }
    return ValidatedCube._(state);
  }

  CubeValidationResult validate(CubeState state) =>
      validateCubies(state.cubies);

  CubeValidationResult validateCubies(Iterable<CubieState> cubies) {
    final errors = <CubeValidationError>{};
    final ids = <String>{};
    final occupied = <GridPosition, CubieState>{};
    final pieces = <CubieDefinition>{};
    final colors = {for (final color in CubeColor.values) color: 0};
    final counts = {for (final kind in CubieKind.values) kind: 0};
    var total = 0;
    for (final cubie in cubies) {
      total++;
      final definition = cubie.definition;
      final home = _byId[cubie.id];
      final slot = _byPosition[cubie.position]!;
      counts[definition.kind] = counts[definition.kind]! + 1;
      for (final color in definition.stickers.values) {
        colors[color] = colors[color]! + 1;
      }
      if (!ids.add(cubie.id)) errors.add(CubeValidationError.duplicateIdentity);
      if (occupied.containsKey(cubie.position)) {
        errors.add(CubeValidationError.duplicatePosition);
      }
      occupied[cubie.position] = cubie;
      if (home == null || home.position != definition.position) {
        errors.add(CubeValidationError.invalidIdentity);
      }
      if (definition.kind != slot.kind ||
          (home != null && definition.kind != home.kind)) {
        errors.add(CubeValidationError.invalidStickerCount);
      }
      if (cubie.orientation.transform(definition.position) != cubie.position) {
        errors.add(CubeValidationError.invalidOrientation);
      }
      final piece = _byColors[_colorMask(definition)];
      if (piece == null || piece.kind != definition.kind) {
        errors.add(CubeValidationError.invalidStickerCombination);
      } else if (!pieces.add(piece)) {
        errors.add(switch (piece.kind) {
          CubieKind.center => CubeValidationError.invalidCenterConfiguration,
          CubieKind.edge => CubeValidationError.duplicateEdge,
          CubieKind.corner => CubeValidationError.duplicateCorner,
        });
      }
      if (home != null &&
          CubeFace.values.any(
            (face) => home.stickers[face] != definition.stickers[face],
          )) {
        errors.add(CubeValidationError.invalidStickerCombination);
      }
      if ((slot.kind == CubieKind.center ||
              definition.kind == CubieKind.center) &&
          (home != slot || piece != slot || definition.kind != slot.kind)) {
        errors.add(CubeValidationError.invalidCenterConfiguration);
      }
    }
    if (total != 26) errors.add(CubeValidationError.invalidCubieCount);
    if (counts[CubieKind.center] != 6 ||
        counts[CubieKind.edge] != 12 ||
        counts[CubieKind.corner] != 8) {
      errors.add(CubeValidationError.invalidPieceCount);
    }
    if (colors.values.any((count) => count != 9)) {
      errors.add(CubeValidationError.invalidColorCount);
    }
    for (final piece in _definitions) {
      if (pieces.contains(piece)) continue;
      errors.add(switch (piece.kind) {
        CubieKind.center => CubeValidationError.invalidCenterConfiguration,
        CubieKind.edge => CubeValidationError.missingEdge,
        CubieKind.corner => CubeValidationError.missingCorner,
      });
    }
    if (errors.isEmpty) _checkReachability(occupied, errors);
    return CubeValidationResult._(errors);
  }

  static void _checkReachability(
    Map<GridPosition, CubieState> occupied,
    Set<CubeValidationError> errors,
  ) {
    var flips = 0;
    var twists = 0;
    var centerParity = 0;
    final edges = <int>[];
    final corners = <int>[];
    for (final slot in _definitions) {
      final cubie = occupied[slot.position]!;
      final home = _byId[cubie.id]!;
      switch (slot.kind) {
        case CubieKind.center:
          final basis = cubie.orientation.values;
          final trace = basis[0] + basis[4] + basis[8];
          if (trace == 1) centerParity ^= 1;
        case CubieKind.edge:
          edges.add(_definitions.indexOf(home));
          final reference = _edgeReference(home.position).solvedColor;
          if (cubie.worldStickers[_edgeReference(slot.position)] != reference) {
            flips++;
          }
        case CubieKind.corner:
          corners.add(_definitions.indexOf(home));
          twists += _cornerTwist(cubie);
      }
    }
    if (flips.isOdd) errors.add(CubeValidationError.invalidEdgeOrientation);
    if (twists % 3 != 0) {
      errors.add(CubeValidationError.invalidCornerOrientation);
    }
    final parity = _parity(edges);
    if (parity != _parity(corners)) {
      errors.add(CubeValidationError.invalidPermutationParity);
    } else if (centerParity != parity) {
      errors.add(CubeValidationError.invalidCenterOrientation);
    }
  }

  static CubeFace _edgeReference(GridPosition position) {
    if (position.y != 0) return position.y > 0 ? CubeFace.up : CubeFace.down;
    return position.z > 0 ? CubeFace.front : CubeFace.back;
  }

  static int _cornerTwist(CubieState cubie) {
    final position = cubie.position;
    final localUp = cubie.orientation.transform(_up);
    if (localUp.y != 0) return 0;
    final xComesFirst = position.x * position.y * position.z > 0;
    return (localUp.x != 0) == xComesFirst ? 1 : 2;
  }

  static final _up = GridPosition(0, 1, 0);

  static int _parity(List<int> permutation) {
    var parity = 0;
    for (var index = 0; index < permutation.length; index++) {
      for (var next = index + 1; next < permutation.length; next++) {
        if (permutation[index] > permutation[next]) parity ^= 1;
      }
    }
    return parity;
  }
}
