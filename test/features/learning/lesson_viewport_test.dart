import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/learning/domain/learning_lesson.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';

void main() {
  for (final frame in LessonFrame.values) {
    testWidgets('$frame uses the displayed top for drags, feedback and reset', (
      tester,
    ) async {
      final whiteUp = frame == LessonFrame.whiteUp;
      final viewport = CubeViewportController(
        flipX: whiteUp,
        flipY: !whiteUp,
        moveLabel: (move) => frame.convert(move).notation,
      );
      addTearDown(viewport.dispose);
      final camera = viewport.camera;
      final sign = whiteUp ? 1.0 : -1.0;
      final yaw = sign * OrbitCameraController.defaultYaw;
      final pitch = sign * OrbitCameraController.defaultPitch;
      expect(camera.yaw, closeTo(yaw, 1e-6));
      expect(camera.pitch, closeTo(pitch, 1e-6));
      expect(camera.isSettled, isTrue);
      camera.orbit(-yaw, -pitch);
      camera.advance(2);

      final renderer = CanvasCubeRenderer();
      final simulator = SimulatorCubit(() async => renderer);
      addTearDown(simulator.close);
      await simulator.initialize();
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: simulator,
            child: Center(
              child: SizedBox.square(
                dimension: 400,
                child: CubeViewport(controller: viewport),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bounds = tester.getRect(find.byType(CubeViewport));
      final pointer = await tester.startGesture(
        bounds.center - const Offset(0, 85),
      );
      await pointer.moveBy(const Offset(-90, 0));
      await tester.pump();
      final label = find.text('U');
      expect(label, findsOneWidget);
      expect(tester.getBottomRight(label).dy, lessThan(bounds.center.dy));
      expect(
        tester.getTopLeft(label).dx,
        lessThan(tester.getBottomRight(label).dx),
      );
      await pointer.up();
      await tester.pumpAndSettle();
      expect(simulator.state.history, [
        CubeMove(whiteUp ? CubeFace.up : CubeFace.down),
      ]);
      expect(renderer.matches(simulator.state.cubeState), isTrue);

      await tester.dragFrom(
        bounds.topLeft + const Offset(12, 12),
        const Offset(90, 0),
      );
      await tester.pumpAndSettle();
      expect(camera.yaw * sign, lessThan(0));
      viewport.resetCamera();
      await tester.pumpAndSettle();
      expect(camera.yaw, closeTo(yaw, 1e-6));
      expect(camera.pitch, closeTo(pitch, 1e-6));
      expect(simulator.state.history, hasLength(1));
    });
  }
}
