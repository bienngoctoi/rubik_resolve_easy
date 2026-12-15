import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../simulator/domain/models/cube_face.dart';
import '../simulator/domain/models/cube_move.dart';
import '../simulator/domain/models/cube_state.dart';
import '../simulator/domain/services/cube_engine.dart';
import '../simulator/presentation/controllers/orbit_camera_controller.dart';
import '../simulator/presentation/rendering/canvas_cube_renderer.dart';

class HeroCube extends StatefulWidget {
  const HeroCube({super.key});

  @override
  State<HeroCube> createState() => _HeroCubeState();
}

class _HeroCubeState extends State<HeroCube> {
  final renderer = CanvasCubeRenderer();
  final camera = OrbitCameraController();

  @override
  void initState() {
    super.initState();
    final cube = const CubeEngine().applySequence(CubeState.solved(), [
      CubeMove(CubeFace.right),
      CubeMove(CubeFace.up, 3),
      CubeMove(CubeFace.front, 2),
    ]);
    renderer.previewTurn(cube, CubeMove(CubeFace.up), -0.35);
    camera.orbit(0.12, 0.06);
    camera.zoomBy(1.04);
    camera.advance(2);
  }

  @override
  void dispose() {
    renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      tween: Tween(
        begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
        end: 1,
      ),
      duration: const Duration(milliseconds: 680),
      curve: Curves.easeOutCubic,
      child: CustomPaint(
        painter: _CubeArt(renderer, camera),
        child: const SizedBox.expand(),
      ),
      builder: (context, progress, child) => Transform.rotate(
        angle: -.13 + .23 * (1 - progress),
        child: Transform.scale(scale: .84 + .16 * progress, child: child),
      ),
    ),
  );
}

class _CubeArt extends CustomPainter {
  const _CubeArt(this.renderer, this.camera);
  final CanvasCubeRenderer renderer;
  final OrbitCameraController camera;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final side = size.shortestSide;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(.13);
    final shadow = Paint()
      ..color = const Color(0x86090825)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * .047);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, side * .42),
        width: side * .58,
        height: side * .065,
      ),
      shadow,
    );
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x49ffffff)
      ..strokeWidth = 1;
    canvas.rotate(-.29);
    for (final scale in [1.32, 1.58]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: side * scale,
          height: side * scale * .37,
        ),
        orbit,
      );
    }
    canvas.restore();
    final glint = Paint()..color = Studio.lime;
    for (final (horizontal, vertical, radius) in [
      (-.48, -.17, .04),
      (.45, -.32, .025),
      (.51, .17, .03),
      (-.57, .21, .014),
    ]) {
      canvas.save();
      canvas.translate(
        center.dx + side * horizontal,
        center.dy + side * vertical,
      );
      final star = Path()..moveTo(0, -side * radius);
      for (var index = 1; index <= 4; index++) {
        final angle = index * math.pi / 2;
        star.quadraticBezierTo(
          0,
          0,
          math.sin(angle) * side * radius,
          -math.cos(angle) * side * radius,
        );
      }
      canvas.drawPath(star, glint);
      glint.color = Colors.white;
      canvas.restore();
    }
    renderer.render(canvas, size, camera);
  }

  @override
  bool shouldRepaint(_CubeArt oldDelegate) => renderer != oldDelegate.renderer;
}
