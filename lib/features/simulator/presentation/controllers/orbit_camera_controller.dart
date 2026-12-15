import 'dart:math' as math;

/// Camera pose and smoothing only: no Flutter, GPU, or Rubik move state.
///
/// Yaw zero looks from +Z and positive yaw moves toward +X. Pitch is the
/// elevation above the XZ plane. UI supplies radians and multiplicative zoom
/// factors, making these calculations independent of viewport dimensions.
final class OrbitCameraController {
  OrbitCameraController();

  static const defaultYaw = 0.62;
  static const defaultPitch = 0.48;
  static const defaultDistance = 8.3;
  static const minDistance = 5.5;
  static const maxDistance = 15.0;
  static const minPitch = -1.35;
  static const maxPitch = 1.35;
  static const _response = 14.0;
  static const _epsilon = 0.00001;

  double _yaw = defaultYaw;
  double _pitch = defaultPitch;
  double _distance = defaultDistance;
  double _targetYaw = defaultYaw;
  double _targetPitch = defaultPitch;
  double _targetDistance = defaultDistance;

  double get yaw => _yaw;
  double get pitch => _pitch;
  double get distance => _distance;
  double get targetDistance => _targetDistance;

  bool get isSettled =>
      _yaw == _targetYaw &&
      _pitch == _targetPitch &&
      _distance == _targetDistance;

  /// Adds orbit angles in radians. Horizontal rotation is unrestricted.
  void orbit(double deltaYaw, double deltaPitch) {
    if (!deltaYaw.isFinite || !deltaPitch.isFinite) return;
    _targetYaw += deltaYaw;
    _targetPitch = (_targetPitch + deltaPitch).clamp(minPitch, maxPitch);
    _rebaseYaw();
  }

  void stop() {
    _targetYaw = _yaw;
    _targetPitch = _pitch;
    _targetDistance = _distance;
  }

  /// A factor greater than one zooms in; less than one zooms out.
  void zoomBy(double factor) {
    if (!factor.isFinite || factor <= 0) return;
    _targetDistance = (_targetDistance / factor).clamp(
      minDistance,
      maxDistance,
    );
  }

  /// Returns to the default pose through the nearest horizontal arc.
  void reset() {
    _targetYaw = _yaw + _shortestAngle(defaultYaw - _yaw);
    _targetPitch = defaultPitch;
    _targetDistance = defaultDistance;
  }

  /// Advances exponential smoothing by elapsed seconds.
  ///
  /// Returns whether the rendered pose changed, allowing an idle viewport to
  /// stop repainting once the target is reached. Negative/non-finite durations
  /// are ignored. Exponential decay is independent of display refresh rate.
  bool advance(double deltaSeconds) {
    if (!deltaSeconds.isFinite || deltaSeconds <= 0 || isSettled) return false;
    final blend = 1 - math.exp(-_response * deltaSeconds);
    _yaw = _approach(_yaw, _targetYaw, blend);
    _pitch = _approach(_pitch, _targetPitch, blend);
    _distance = _approach(_distance, _targetDistance, blend);
    _rebaseYaw();
    return true;
  }

  static double _approach(double value, double target, double blend) {
    final next = value + (target - value) * blend;
    return (target - next).abs() < _epsilon ? target : next;
  }

  static double _shortestAngle(double angle) =>
      (angle + math.pi) % (math.pi * 2) - math.pi;

  // Shift current and target together, preserving their difference. A long
  // orbit session cannot accumulate enormous angles or make reset spin twice.
  void _rebaseYaw() {
    if (_yaw.abs() <= math.pi * 2) return;
    final shift = (_yaw / (math.pi * 2)).truncate() * math.pi * 2;
    _yaw -= shift;
    _targetYaw -= shift;
  }
}
