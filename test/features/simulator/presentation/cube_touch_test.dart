import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  late CanvasCubeRenderer renderer;
  late CubeAnimationController animation;
  late CubeViewportController viewport;
  late Rect bounds;
  const swipe = Offset(90, 0);

  Future<void> mount(WidgetTester tester) async {
    renderer = CanvasCubeRenderer();
    final cubit = SimulatorCubit(() async => renderer);
    addTearDown(cubit.close);
    await cubit.initialize();
    animation = cubit.state.animation!;
    viewport = CubeViewportController();
    addTearDown(viewport.dispose);
    final camera = viewport.camera;
    camera.orbit(-camera.yaw, -camera.pitch);
    camera.advance(2);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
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
    bounds = tester.getRect(find.byType(CubeViewport));
  }

  Offset front(double column, double row) {
    final camera = renderer.cameraFor(bounds.size, viewport.camera);
    final projection = camera.getViewTransform(bounds.size);
    final point = projection.transform(vm.Vector4(column, row, 1.5, 1));
    return bounds.center +
        Offset(point.x * bounds.width, -point.y * bounds.height) /
            (2 * point.w);
  }

  Future<TestGesture> preview(WidgetTester tester) async {
    final finger = await tester.startGesture(front(0, 1), pointer: 1);
    await finger.moveBy(swipe / 3);
    await tester.pump();
    await finger.moveBy(swipe * (2 / 3));
    await tester.pump();
    expect(animation.isGesturing, isTrue);
    expect(renderer.matches(animation.cubeState), isFalse);
    return finger;
  }

  void expectRestored() {
    expect(animation.history, isEmpty);
    expect(animation.isBusy, isFalse);
    expect(animation.cubeState.isSolved, isTrue);
    expect(renderer.matches(animation.cubeState), isTrue);
  }

  testWidgets('Auto previews U before release and a reverse drag solves it', (
    tester,
  ) async {
    await mount(tester);
    final solved = animation.cubeState;
    final finger = await preview(tester);
    expect(animation.cubeState, solved);
    expect(animation.history, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    final move = CubeMove(CubeFace.up);
    expect(animation.history, [move]);
    expect(animation.cubeState.isSolved, isFalse);
    expect(renderer.matches(animation.cubeState), isTrue);

    await tester.dragFrom(front(0, 1), -swipe);
    await tester.pumpAndSettle();
    expect(animation.history, [move, move.inverse]);
    expect(animation.cubeState, solved);
    expect(renderer.matches(solved), isTrue);
    expect(viewport.camera.yaw, 0);
    expect(viewport.camera.pitch, 0);
  });

  testWidgets('Auto maps an upward drag on the right column to R', (
    tester,
  ) async {
    await mount(tester);
    await tester.dragFrom(front(1, 0), const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(animation.history, [CubeMove(CubeFace.right)]);
    expect(renderer.matches(animation.cubeState), isTrue);
  });

  testWidgets('Short, cancelled and retracted drags restore the cube', (
    tester,
  ) async {
    await mount(tester);
    await tester.dragFrom(front(0, 1), const Offset(22, 0));
    await tester.pumpAndSettle();
    expectRestored();

    final cancelled = await preview(tester);
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expectRestored();

    final retracted = await preview(tester);
    await retracted.moveTo(front(0, 1));
    await retracted.up();
    await tester.pumpAndSettle();
    expectRestored();
  });

  testWidgets('Adding a second finger cancels the turn and allows zoom', (
    tester,
  ) async {
    await mount(tester);
    final distance = viewport.camera.distance;
    final first = await preview(tester);
    final second = await tester.startGesture(front(0, 1) - swipe, pointer: 2);
    for (var step = 0; step < 3; step++) {
      await first.moveBy(const Offset(20, 0));
      await second.moveBy(const Offset(-20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(animation.isGesturing, isFalse);
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
    expectRestored();
    expect(viewport.camera.distance, lessThan(distance));
  });

  testWidgets('Dragging outside the cube orbits without turning a layer', (
    tester,
  ) async {
    await mount(tester);
    await tester.dragFrom(bounds.topLeft + const Offset(15, 15), swipe);
    await tester.pumpAndSettle();
    expect(viewport.camera.yaw.abs(), greaterThan(0.1));
    expectRestored();
  });

  testWidgets('A drag cannot add a turn while another move animates', (
    tester,
  ) async {
    await mount(tester);
    final move = CubeMove(CubeFace.down);
    animation.enqueue(move);
    await tester.pump();
    expect(animation.isAnimating, isTrue);
    await tester.dragFrom(front(0, 1), swipe);
    await tester.pumpAndSettle();
    expect(animation.history, [move]);
    expect(renderer.matches(animation.cubeState), isTrue);
  });

  testWidgets('Reset or a button move invalidates an earlier pointer', (
    tester,
  ) async {
    await mount(tester);
    final pending = await tester.startGesture(front(0, 1));
    animation.reset();
    await pending.moveBy(swipe);
    await pending.up();
    await tester.pumpAndSettle();
    expectRestored();
    final active = await preview(tester);
    animation.enqueue(CubeMove(CubeFace.right));
    expect(animation.pendingCount, 0);
    animation.reset();
    await active.up();
    await tester.pumpAndSettle();
    expectRestored();
  });

  testWidgets('Pausing during a drag discards its pending turn', (
    tester,
  ) async {
    await mount(tester);
    final finger = await preview(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await finger.up();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expectRestored();
  });

  testWidgets('Resizing during a drag cannot commit the stale pick', (
    tester,
  ) async {
    await mount(tester);
    final finger = await preview(tester);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = const Size(720, 460);
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expectRestored();
  });

  testWidgets(
    'Orbit mode overrides a valid sticker drag and Auto restores picking',
    (tester) async {
      await mount(tester);
      animation.setMode(CubeInteractionMode.orbit);
      await tester.dragFrom(front(0, 1), swipe);
      await tester.pumpAndSettle();
      expect(viewport.camera.yaw.abs(), greaterThan(0.1));
      expectRestored();
      viewport.orbitBy(-viewport.camera.yaw, 0);
      await tester.pumpAndSettle();
      animation.setMode(CubeInteractionMode.auto);
      await tester.dragFrom(front(0, 1), swipe);
      await tester.pumpAndSettle();
      expect(animation.history, [CubeMove(CubeFace.up)]);
    },
  );

  testWidgets('A middle slice or ambiguous diagonal leaves state unchanged', (
    tester,
  ) async {
    await mount(tester);
    await tester.dragFrom(front(0, 1), const Offset(0, 90));
    await tester.pumpAndSettle();
    await tester.dragFrom(front(1, 1), const Offset(80, 80));
    await tester.pumpAndSettle();
    expectRestored();
    expect(viewport.camera.yaw, 0);
    expect(viewport.camera.pitch, 0);
  });

  testWidgets('Manual mode turns the selected face regardless of the hit', (
    tester,
  ) async {
    await mount(tester);
    animation.selectFace(CubeFace.back);
    animation.setTurnMode(true);
    await tester.pump();
    await tester.dragFrom(front(0, 1), swipe);
    await tester.pumpAndSettle();
    expect(animation.history, [CubeMove(CubeFace.back)]);
    expect(renderer.matches(animation.cubeState), isTrue);
  });
}
