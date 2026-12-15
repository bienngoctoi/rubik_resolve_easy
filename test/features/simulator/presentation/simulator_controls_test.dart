import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/app/theme/app_theme.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/simulator_controls.dart';

void main() {
  testWidgets('face and interaction controls send intent to the real engine', (
    tester,
  ) async {
    final cubit = await _pumpPanel(tester);
    final controller = cubit.animation!;

    await _tap(tester, 'select_face_R');
    expect(controller.selectedFace, CubeFace.right);
    await _tap(tester, 'mode_turn');
    expect(controller.turnMode, isTrue);
    await _tap(tester, 'selected_move_R');
    expect(controller.pendingCount, 1);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('mode_orbit')))
          .onPressed,
      isNull,
    );

    controller.advance(1);
    await tester.pump();
    expect(controller.history, [CubeMove(CubeFace.right)]);
    expect(
      controller.cubeState,
      const CubeEngine().apply(CubeState.solved(), CubeMove(CubeFace.right)),
    );
    expect(cubit.renderer!.matches(controller.cubeState), isTrue);
    await _tap(tester, 'mode_orbit');
    expect(controller.turnMode, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'all 18 controls, history, undo, redo, reset and queue are wired',
    (tester) async {
      final cubit = await _pumpPanel(tester);
      final controller = cubit.animation!;
      await _tap(tester, 'all_moves_toggle');
      for (final face in CubeFace.values) {
        for (final turns in [1, 2, 3]) {
          final notation = CubeMove(face, turns).notation;
          expect(find.byKey(ValueKey('move_$notation')), findsOneWidget);
        }
      }

      await _tap(tester, 'move_F2');
      controller.advance(1);
      await tester.pump();
      expect(controller.history, [CubeMove(CubeFace.front, 2)]);
      expect(find.text('History'), findsOneWidget);

      await _tap(tester, 'action_undo');
      controller.advance(1);
      await tester.pump();
      expect(controller.cubeState.isSolved, isTrue);
      expect(controller.redoCount, 1);
      await _tap(tester, 'action_redo');
      controller.advance(1);
      await tester.pump();
      expect(controller.history, [CubeMove(CubeFace.front, 2)]);

      await _tap(tester, 'action_reset_cube');
      expect(controller.cubeState.isSolved, isTrue);
      expect(controller.history, isEmpty);
      expect(controller.redoCount, 0);
      await _tap(tester, 'action_scramble');
      expect(controller.pendingCount, 20);
      expect(controller.scrambleNotation.split(' '), hasLength(20));
      expect(find.text('Scramble'), findsNWidgets(2));
      await _tap(tester, 'action_clear_queue');
      expect(controller.pendingCount, 0);
      expect(controller.history, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [186.0, 280.0, 350.0]) {
    testWidgets('expanded controls fit width $width with enlarged text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpPanel(tester, width: width);
      await _tap(tester, 'all_moves_toggle');
      expect(find.byKey(const ValueKey('move_B2')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<SimulatorCubit> _pumpPanel(
  WidgetTester tester, {
  double width = 350,
}) async {
  final cubit = SimulatorCubit(() async => CanvasCubeRenderer());
  addTearDown(cubit.close);
  await cubit.initialize();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: 400,
            child: BlocProvider.value(
              value: cubit,
              child: const SingleChildScrollView(child: SimulatorControls()),
            ),
          ),
        ),
      ),
    ),
  );
  expect(find.byKey(const ValueKey('mode_turn')), findsNothing);
  await _tap(tester, 'manual_toggle');
  return cubit;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
