import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';

void main() {
  test('orbit smooths rather than immediately snapping to input', () {
    final camera = OrbitCameraController();
    camera.orbit(1, 0.2);
    expect(camera.yaw, OrbitCameraController.defaultYaw);
    expect(camera.isSettled, isFalse);
    expect(camera.advance(1 / 60), isTrue);
    expect(camera.yaw, greaterThan(OrbitCameraController.defaultYaw));
    expect(camera.yaw, lessThan(OrbitCameraController.defaultYaw + 1));
    camera.advance(2);
    expect(camera.yaw, closeTo(OrbitCameraController.defaultYaw + 1, 0.00001));
    expect(camera.isSettled, isTrue);
    expect(camera.advance(1 / 60), isFalse);
  });

  test('smoothing follows the same curve at different frame rates', () {
    final oneStep = OrbitCameraController()..orbit(1, -0.8);
    final sixtySteps = OrbitCameraController()..orbit(1, -0.8);
    oneStep.zoomBy(1.2);
    sixtySteps.zoomBy(1.2);
    oneStep.advance(0.2);
    for (var i = 0; i < 12; i++) {
      sixtySteps.advance(1 / 60);
    }
    expect(sixtySteps.yaw, closeTo(oneStep.yaw, 1e-10));
    expect(sixtySteps.pitch, closeTo(oneStep.pitch, 1e-10));
    expect(sixtySteps.distance, closeTo(oneStep.distance, 1e-10));
  });

  test('zoom and vertical orbit stay within safe limits', () {
    final camera = OrbitCameraController();
    camera.zoomBy(10000);
    camera.orbit(0, 100);
    camera.advance(3);
    expect(camera.distance, OrbitCameraController.minDistance);
    expect(camera.pitch, OrbitCameraController.maxPitch);
    camera.zoomBy(0.00001);
    camera.orbit(0, -100);
    camera.advance(3);
    expect(camera.distance, OrbitCameraController.maxDistance);
    expect(camera.pitch, OrbitCameraController.minPitch);
  });

  test('horizontal orbit crosses every side and reset takes a short arc', () {
    final camera = OrbitCameraController();
    camera.orbit(math.pi * 2 * 17 + 2, 0.5);
    camera.zoomBy(1.2);
    camera.advance(3);
    final beforeReset = camera.yaw;
    camera.reset();
    camera.advance(3);
    expect((camera.yaw - beforeReset).abs(), lessThanOrEqualTo(math.pi));
    expect(
      math.cos(camera.yaw),
      closeTo(math.cos(OrbitCameraController.defaultYaw), 0.00001),
    );
    expect(
      math.sin(camera.yaw),
      closeTo(math.sin(OrbitCameraController.defaultYaw), 0.00001),
    );
    expect(camera.pitch, OrbitCameraController.defaultPitch);
    expect(camera.distance, OrbitCameraController.defaultDistance);
    expect(camera.isSettled, isTrue);
  });

  test('invalid input cannot poison camera matrices', () {
    final camera = OrbitCameraController();
    camera.orbit(double.nan, 0);
    camera.orbit(0, double.infinity);
    camera.zoomBy(0);
    camera.zoomBy(-1);
    camera.zoomBy(double.nan);
    expect(camera.advance(double.infinity), isFalse);
    expect(camera.advance(-1), isFalse);
    expect(camera.isSettled, isTrue);
    expect(camera.yaw, OrbitCameraController.defaultYaw);
    expect(camera.distance, OrbitCameraController.defaultDistance);
  });
}
