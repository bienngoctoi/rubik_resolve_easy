import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rubik_resolve_easy/app/app.dart';
import 'package:rubik_resolve_easy/app/di/injection.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_3d_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';

// Run with --enable-impeller --enable-flutter-gpu. This pumps the production
// app, engine, animation owner and Scene graph together, using the host GPU.
void main() {
  testWidgets(
    'layer gestures, queue, history and lifecycle stay synchronized in the app',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await GetIt.instance.reset();
      addTearDown(() => GetIt.instance.reset());
      final renderer = (await tester.runAsync(Cube3DRenderer.create))!;
      addTearDown(renderer.dispose);
      late SimulatorCubit cubit;
      GetIt.instance.registerFactory<SimulatorCubit>(
        () => cubit = SimulatorCubit(() async => renderer),
      );
      await _openSimulator(tester);
      expect(cubit.state.status, SimulatorStatus.ready);
      final animation = cubit.animation!;
      final viewportFinder = find.byType(CubeViewport);
      final viewport = tester.widget<CubeViewport>(viewportFinder);
      final camera = viewport.controller.camera;
      final originalYaw = camera.yaw;
      final originalPitch = camera.pitch;
      final originalDistance = camera.distance;
      final right = CubeMove(CubeFace.right);

      await _tapControl(tester, 'manual_toggle');
      await _tapControl(tester, 'select_face_R');
      await _tapControl(tester, 'mode_turn');
      expect(animation.selectedFace, CubeFace.right);
      expect(animation.turnMode, isTrue);

      await tester.dragFrom(
        tester.getCenter(viewportFinder),
        const Offset(140, 0),
      );
      await tester.pumpAndSettle();
      expect(animation.history, [right]);
      expect(
        animation.cubeState,
        const CubeEngine().apply(CubeState.solved(), right),
      );
      expect(renderer.matches(animation.cubeState), isTrue);
      expect(camera.yaw, originalYaw);
      expect(camera.pitch, originalPitch);
      expect(camera.distance, originalDistance);

      await tester.dragFrom(
        tester.getCenter(viewportFinder),
        const Offset(-140, 0),
      );
      await tester.pumpAndSettle();
      expect(animation.history, [right, right.inverse]);
      expect(animation.cubeState, CubeState.solved());
      expect(renderer.matches(animation.cubeState), isTrue);

      // A sub-threshold swipe returns to the exact committed transforms.
      final beforeCancel = animation.cubeState;
      final historyBeforeCancel = List<CubeMove>.of(animation.history);
      await tester.dragFrom(
        tester.getCenter(viewportFinder),
        const Offset(25, 0),
      );
      await tester.pumpAndSettle();
      expect(animation.history, historyBeforeCancel);
      expect(animation.cubeState, beforeCancel);
      expect(renderer.matches(animation.cubeState), isTrue);

      // Pointer cancellation must roll back even a visibly displaced layer.
      final gesture = await tester.startGesture(
        tester.getCenter(viewportFinder),
      );
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(animation.isGesturing, isTrue);
      expect(renderer.matches(animation.cubeState), isFalse);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(animation.history, historyBeforeCancel);
      expect(animation.cubeState, beforeCancel);
      expect(renderer.matches(animation.cubeState), isTrue);

      await _tapControl(tester, 'action_undo');
      expect(animation.history, [right]);
      expect(animation.cubeState.isSolved, isFalse);
      expect(renderer.matches(animation.cubeState), isTrue);
      await _tapControl(tester, 'action_redo');
      expect(animation.history, [right, right.inverse]);
      expect(animation.cubeState.isSolved, isTrue);

      // Enqueue a second button move while the first layer is transitioning.
      await _revealControl(tester, 'selected_move_R');
      await tester.tap(find.byKey(const ValueKey('selected_move_R')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(animation.isAnimating, isTrue);
      await tester.tap(find.byKey(const ValueKey("selected_move_R'")));
      expect(animation.pendingCount, 1);
      await tester.pumpAndSettle();
      expect(animation.history, [right, right.inverse, right, right.inverse]);
      expect(animation.cubeState.isSolved, isTrue);
      expect(renderer.matches(animation.cubeState), isTrue);

      // Pausing freezes the in-flight transform and committed logical state.
      await tester.tap(find.byKey(const ValueKey('selected_move_R')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 48));
      expect(animation.isAnimating, isTrue);
      final pausedState = animation.cubeState;
      final pausedHistoryLength = animation.history.length;
      final pausedTransforms = _transforms(renderer);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 2));
      expect(animation.cubeState, pausedState);
      expect(animation.history, hasLength(pausedHistoryLength));
      expect(_transforms(renderer), pausedTransforms);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(animation.history, hasLength(pausedHistoryLength + 1));
      expect(renderer.matches(animation.cubeState), isTrue);

      await _tapControl(tester, 'action_reset_cube');
      expect(animation.cubeState, CubeState.solved());
      expect(animation.history, isEmpty);
      expect(animation.redoCount, 0);
      expect(renderer.matches(animation.cubeState), isTrue);

      // The regular Phase 1 layout suite covers loading. Check the ready
      // renderer plus its populated controls at these small sizes as well.
      for (final size in [const Size(320, 568), const Size(640, 360)]) {
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        await tester.pumpAndSettle();
        expect(cubit.state.status, SimulatorStatus.ready);
        expect(viewportFinder, findsOneWidget);
        expect(tester.getSize(viewportFinder).shortestSide, greaterThan(80));
        expect(tester.takeException(), isNull, reason: 'Ready layout at $size');
        expect(renderer.matches(animation.cubeState), isTrue);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'an unrestorable real renderer is hidden without committing the move',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await GetIt.instance.reset();
      addTearDown(() => GetIt.instance.reset());
      final renderer = (await tester.runAsync(Cube3DRenderer.create))!;
      addTearDown(renderer.dispose);
      late SimulatorCubit cubit;
      GetIt.instance.registerFactory<SimulatorCubit>(
        () => cubit = SimulatorCubit(() async => renderer),
      );
      await _openSimulator(tester);
      expect(cubit.state.status, SimulatorStatus.ready);
      final animation = cubit.animation!;
      final committedState = animation.cubeState;
      final committedHistory = List<CubeMove>.of(animation.history);

      // Fault injection uses the actual Scene owner. Both the attempted
      // preview and rollback now fail, so showing that graph is unsafe.
      renderer.dispose();
      animation.enqueue(CubeMove(CubeFace.right));
      await tester.pumpAndSettle();

      expect(cubit.state.status, SimulatorStatus.failure);
      expect(cubit.renderer, isNull);
      expect(cubit.animation, isNull);
      expect(find.text('The studio could not open'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byKey(const ValueKey('cube_scene_paint')), findsNothing);
      expect(animation.cubeState, committedState);
      expect(animation.history, committedHistory);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

Future<void> _openSimulator(WidgetTester tester) async {
  configureDependencies();
  await tester.pumpWidget(const RubikApp());
  await tester.tap(find.byKey(const ValueKey('play_now')));
  await tester.pumpAndSettle();
}

Future<void> _revealControl(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

Future<void> _tapControl(WidgetTester tester, String key) async {
  await _revealControl(tester, key);
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

Map<String, List<double>> _transforms(Cube3DRenderer renderer) => {
  for (final entry in renderer.cubieNodes.entries)
    entry.key: entry.value.localTransform.storage.toList(growable: false),
};
