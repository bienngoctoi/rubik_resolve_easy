import 'dart:math' as math;
import 'dart:ui';

import '../rendering/cube_picker.dart';
import '../rendering/cube_renderer.dart';
import 'cube_animation_controller.dart';
import 'orbit_camera_controller.dart';

final class CubeTouchController {
  CubeTouchController(this._animation);

  final CubeAnimationController _animation;
  final _pointers = <int>{};
  Offset? _start;
  CubePicker? _picker;
  CubeHit? _hit;
  CubeDrag? _drag;
  bool _started = false;
  bool _orbit = false;
  Path? _outline;

  bool get orbiting => _orbit;
  bool get trackingTurn => _start != null;
  Path? get outline => _outline;

  void down(
    int pointer,
    Offset point,
    Size size,
    CubeRenderer renderer,
    OrbitCameraController orbit,
  ) {
    _pointers.add(pointer);
    if (_pointers.length > 1) {
      cancel();
      return;
    }
    if (_animation.mode == CubeInteractionMode.orbit) {
      _orbit = true;
      return;
    }
    if (!_animation.turnMode) {
      final picker = CubePicker(
        renderer.cameraFor(size, orbit),
        size,
        surface: renderer.stickerSurface,
      );
      final hit = picker.pick(_animation.cubeState, point);
      if (hit == null || hit.cubie.worldStickers.length == 1) {
        _orbit = true;
        return;
      }
      if (_animation.isBusy) return;
      orbit.stop();
      _picker = picker;
      _hit = hit;
      _outline = picker.stickerOutline(hit);
    }
    if (!_animation.isBusy) _start = point;
  }

  void move(int pointer, Offset point, Size size) {
    final start = _start;
    if (start == null || !_pointers.contains(pointer)) return;
    final delta = point - start;
    final hit = _hit;
    if (!delta.isFinite || (_picker != null && _picker!.size != size)) {
      cancel();
      return;
    }
    if (!_started) {
      if (hit != null) {
        _drag = _picker!.resolve(hit, delta);
        if (_drag == null) return;
      } else if (delta.dx.abs() < 10) {
        return;
      }
      _outline = null;
      _started = _animation.beginGesture(directMove: _drag?.move);
      if (!_started) {
        cancel();
        return;
      }
    }
    _animation.previewGesture(
      _drag?.quarterTurns(delta) ?? delta.dx / math.max(90, size.width * 0.35),
    );
  }

  void up(int pointer, {bool cancelled = false}) {
    if (!_pointers.remove(pointer)) return;
    _finish(cancelled);
  }

  void cancel({bool clearPointers = false}) {
    if (clearPointers) _pointers.clear();
    _finish(true);
  }

  void _finish(bool cancelled) {
    final started = _started;
    _started = false;
    _orbit = false;
    _start = null;
    _picker = null;
    _hit = null;
    _drag = null;
    _outline = null;
    if (started && _animation.isGesturing) {
      _animation.finishGesture(cancel: cancelled);
    }
  }
}
