import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vector_math/vector_math.dart' as vm;

import '../../domain/models/cube_color.dart';
import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/models/cubie_state.dart';
import '../controllers/orbit_camera_controller.dart';
import 'cube_renderer.dart';

final class CanvasCubeRenderer extends CubeRenderer {
  static const _faceOffset = 0.48;

  @override
  double get stickerSurface => 1 + _faceOffset;

  static final _faces = {
    for (final face in CubeFace.values)
      face: CubeRenderer.faceTransform(face, _faceOffset),
  };
  static final _body = _roundedSquare(0.96, 0.05);
  static final _sticker = _roundedSquare(0.83, 0.075);
  static final _light = vm.Vector3(0.7, 1, 0.5).normalized();
  static const _colors = {
    CubeColor.white: ui.Color(0xfff0f5ff),
    CubeColor.yellow: ui.Color(0xffffd109),
    CubeColor.red: ui.Color(0xffeb0b16),
    CubeColor.orange: ui.Color(0xffff5209),
    CubeColor.green: ui.Color(0xff0bb85c),
    CubeColor.blue: ui.Color(0xff0e57f2),
  };

  final _fill = ui.Paint();
  final _edge = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 0.012
    ..color = const ui.Color(0x38ffffff);
  CubeState _state = CubeState.solved();
  CubeMove? _move;
  vm.Matrix4 _rotation = vm.Matrix4.identity();
  bool _disposed = false;

  static ui.RRect _roundedSquare(double side, double radius) =>
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromCenter(center: ui.Offset.zero, width: side, height: side),
        ui.Radius.circular(radius),
      );

  @override
  void synchronize(CubeState state) {
    if (_disposed) throw StateError('The cube renderer is disposed.');
    _state = state;
    _move = null;
  }

  @override
  void previewTurn(CubeState before, CubeMove move, double angleRadians) {
    if (_disposed) throw StateError('The cube renderer is disposed.');
    _rotation = CubeRenderer.turnRotation(move, angleRadians);
    _state = before;
    _move = move;
  }

  @override
  bool matches(CubeState state) =>
      !_disposed && _move == null && _state == state;

  @override
  void render(
    ui.Canvas canvas,
    ui.Size size,
    OrbitCameraController orbit, {
    double pixelRatio = 1,
  }) {
    if (_disposed || size.isEmpty) return;
    final camera = cameraFor(size, orbit);
    final view = camera.getViewTransform(size);
    final eye = camera.position;
    final move = _move;
    final turnInFront =
        move != null && eye.dot(_faces[move.face]!.forward) > 0.5;
    final pieces =
        <({CubieState cubie, vm.Matrix4 pose, bool near, double depth})>[];
    for (final cubie in _state.cubies) {
      final position = cubie.position;
      final turning = move?.affects(position) ?? false;
      final pose = turning ? _rotation.clone() : vm.Matrix4.identity();
      pose.translateByDouble(
        position.x.toDouble(),
        position.y.toDouble(),
        position.z.toDouble(),
        1,
      );
      pieces.add((
        cubie: cubie,
        pose: pose,
        near: turning == turnInFront,
        depth: eye.distanceToSquared(pose.getTranslation()),
      ));
    }
    pieces.sort((first, second) {
      if (first.near != second.near) return first.near ? 1 : -1;
      return second.depth.compareTo(first.depth);
    });

    canvas.save();
    canvas.clipRect(ui.Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 2, -size.height / 2);
    for (final piece in pieces) {
      final toEye = eye - piece.pose.getTranslation();
      for (final face in _faces.entries) {
        final normal = piece.pose.rotated3(face.value.forward);
        if (normal.dot(toEye) <= _faceOffset) continue;
        final transform = view * piece.pose * face.value;
        final sticker = piece.cubie.worldStickers[face.key];
        final light = normal.dot(_light).clamp(0.0, 1.0);
        canvas.save();
        canvas.transform(Float64List.fromList(transform.storage));
        _fill.color = ui.Color.lerp(
          const ui.Color(0xff090d14),
          const ui.Color(0xff303946),
          light,
        )!;
        canvas.drawRRect(_body, _fill);
        if (sticker != null) {
          _fill.color = ui.Color.lerp(
            const ui.Color(0xff000000),
            _colors[sticker],
            0.77 + 0.23 * light,
          )!;
          canvas.drawRRect(_sticker, _fill);
          canvas.drawRRect(_sticker, _edge);
        }
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  void dispose() => _disposed = true;
}
