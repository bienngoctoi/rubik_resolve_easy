import 'dart:ui';

import 'package:flutter_scene/scene.dart' as scene;
import 'package:vector_math/vector_math.dart' as vm;

import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/models/cubie_state.dart';

vm.Vector3 _normal(CubeFace face) => vm.Vector3(
  face.normalX.toDouble(),
  face.normalY.toDouble(),
  face.normalZ.toDouble(),
);

double _dot(Offset first, Offset second) =>
    first.dx * second.dx + first.dy * second.dy;

final class CubeHit {
  CubeHit._(this.cubie, this.face, this.point);

  final CubieState cubie;
  final CubeFace face;
  final vm.Vector3 point;
  vm.Vector3 get normal => _normal(face);
}

final class CubeDrag {
  CubeDrag._(this.move, this._clockwise, this._distance);

  final CubeMove move;
  final Offset _clockwise;
  final double _distance;

  double quarterTurns(Offset delta) =>
      (_dot(delta, _clockwise) / _distance).clamp(-1.0, 1.0);
}

final class CubePicker {
  CubePicker(scene.PerspectiveCamera camera, this.size, {this.surface = 1.5})
    : _eye = camera.position.clone(),
      _view = camera.getViewTransform(size);

  final Size size;
  final double surface;
  final vm.Vector3 _eye;
  final vm.Matrix4 _view;

  Offset _project(vm.Vector3 point) {
    final clip = _view.perspectiveTransform(point.clone());
    return Offset(
      (1 + clip.x) * size.width / 2,
      (1 - clip.y) * size.height / 2,
    );
  }

  Path stickerOutline(CubeHit hit) {
    final slot = hit.cubie.position;
    final center =
        vm.Vector3(slot.x.toDouble(), slot.y.toDouble(), slot.z.toDouble()) +
        hit.normal.scaled(surface - 1);
    final first = vm.Vector3.zero()..[(hit.face.axis + 1) % 3] = 0.42;
    final second = vm.Vector3.zero()..[(hit.face.axis + 2) % 3] = 0.42;
    return Path()..addPolygon([
      _project(center + first + second),
      _project(center + first - second),
      _project(center - first - second),
      _project(center - first + second),
    ], true);
  }

  CubeHit? pick(CubeState state, Offset point) {
    if (size.isEmpty || !size.contains(point)) return null;
    final inverse = vm.Matrix4.tryInvert(_view);
    if (inverse == null) return null;
    final far = inverse.perspectiveTransform(
      vm.Vector3(
        2 * point.dx / size.width - 1,
        1 - 2 * point.dy / size.height,
        1,
      ),
    );
    final ray = far - _eye;
    for (final face in CubeFace.values) {
      final normal = _normal(face);
      final origin = _eye.dot(normal);
      final direction = ray.dot(normal);
      if (origin <= surface || direction >= 0) continue;
      final hit = _eye + ray.scaled((surface - origin) / direction);
      final first = hit[(face.axis + 1) % 3];
      final second = hit[(face.axis + 2) % 3];
      if (first.abs() > surface || second.abs() > surface) continue;
      if ((first - first.round()).abs() > 0.46 ||
          (second - second.round()).abs() > 0.46) {
        return null;
      }
      final center = hit - normal.scaled(surface - 1);
      for (final cubie in state.cubies) {
        final slot = cubie.position;
        if (cubie.worldStickers.containsKey(face) &&
            slot.x == center.x.round() &&
            slot.y == center.y.round() &&
            slot.z == center.z.round()) {
          return CubeHit._(cubie, face, hit);
        }
      }
    }
    return null;
  }

  CubeDrag? resolve(CubeHit hit, Offset dragDelta) {
    if (!dragDelta.isFinite || dragDelta.distance < 10) return null;
    final direction = dragDelta / dragDelta.distance;
    final axes = [CubeFace.right, CubeFace.up, CubeFace.front];
    Offset tangent(int axis) {
      final half = hit.normal.cross(_normal(axes[axis])).scaled(0.5);
      return _project(hit.point + half) - _project(hit.point - half);
    }

    final first = (hit.face.axis + 1) % 3;
    final second = (hit.face.axis + 2) % 3;
    final row = tangent(first);
    final column = tangent(second);
    if (row.distance < 1 || column.distance < 1) return null;
    final alongRow = _dot(direction, row).abs() / row.distance;
    final alongColumn = _dot(direction, column).abs() / column.distance;
    if ((alongRow - alongColumn).abs() < 0.035) return null;
    final useRow = alongRow > alongColumn;
    if ((useRow ? alongRow : alongColumn) < 0.76) return null;
    final axis = useRow ? first : second;
    final projected = useRow ? row : column;
    for (final layer in CubeFace.values) {
      if (layer.axis != axis || !layer.contains(hit.cubie.position)) continue;
      final clockwise = projected * (_normal(layer)[axis] / projected.distance);
      final move = CubeMove(layer, _dot(dragDelta, clockwise) > 0 ? 1 : 3);
      return CubeDrag._(
        move,
        clockwise,
        (projected.distance * 1.8).clamp(80.0, 200.0),
      );
    }
    return null;
  }
}
