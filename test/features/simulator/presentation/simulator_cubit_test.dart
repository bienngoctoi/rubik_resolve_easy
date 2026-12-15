import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';

void main() {
  final right = CubeMove(CubeFace.right);
  final up = CubeMove(CubeFace.up);
  late SimulatorCubit cubit;
  late CubeAnimationController animation;
  late Duration now;
  late int userMoves;
  late List<Duration> solves;

  setUp(() async {
    now = Duration.zero;
    userMoves = 0;
    solves = [];
    cubit = SimulatorCubit(
      () async => CanvasCubeRenderer(),
      now: () => now,
      onUserMove: () => userMoves++,
      onSolved: solves.add,
    );
    await cubit.initialize();
    animation = cubit.animation!;
  });

  tearDown(() async {
    if (!cubit.isClosed) await cubit.close();
  });

  test('snapshots follow commits and queue changes without frame updates', () {
    final initial = cubit.state;
    expect(initial.status, SimulatorStatus.ready);
    expect(initial.isSolved, isTrue);
    expect(initial.canUndo, isFalse);
    animation.enqueueAll([right, up]);
    expect(cubit.state.pendingCount, 2);
    expect(cubit.state.isBusy, isTrue);
    animation.advance(0.01);
    final turning = cubit.state;
    expect(turning.pendingCount, 1);
    animation.advance(0.01);
    expect(cubit.state, same(turning));
    expect(userMoves, 0);
    animation.advance(10);
    final committed = cubit.state;
    expect(committed.history, [right, up]);
    expect(committed.moveCount, 2);
    expect(committed.timerRunning, isFalse);
    expect(committed.canUndo, isTrue);
    expect(userMoves, 2);
    expect(() => committed.history.clear(), throwsUnsupportedError);
    expect(initial.history, isEmpty);
    expect(turning.cubeState, CubeState.solved());
    cubit.undo();
    expect(cubit.state.canUndo, isFalse);
    animation.advance(1);
    expect(cubit.state.moveCount, 1);
    expect(cubit.state.canRedo, isTrue);
    cubit.redo();
    animation.advance(1);
    expect(cubit.state.moveCount, 2);
    expect(cubit.state.cubeState, committed.cubeState);
    expect(userMoves, 2);
    expect(solves, isEmpty);
  });

  testWidgets('only manual turns after a full scramble time a solve', (
    tester,
  ) async {
    animation.enqueue(right);
    animation.advance(1);
    final expected = const CubeScrambler().scramble(
      length: 4,
      random: Random(29),
    );
    cubit.scramble(length: 4, random: Random(29));
    expect(cubit.state.history, isEmpty);
    expect(cubit.state.isScrambling, isTrue);
    expect(cubit.state.scrambleNotation, expected.notation);
    animation.advance(0.37);
    expect(cubit.state.moveCount, 0);
    expect(cubit.state.awaitingFirstMove, isFalse);
    animation.advance(10);
    expect(cubit.state.history, expected.moves);
    expect(cubit.state.cubeState, expected.state);
    expect(cubit.state.isScrambling, isFalse);
    expect(cubit.state.awaitingFirstMove, isTrue);
    expect(userMoves, 1);
    now = const Duration(seconds: 15);
    animation.enqueueAll(const CubeEngine().inverseSequence(expected.moves));
    expect(cubit.state.timerRunning, isTrue);
    expect(cubit.state.awaitingFirstMove, isFalse);
    now += const Duration(milliseconds: 1120);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cubit.state.elapsed, const Duration(milliseconds: 1120));
    now += const Duration(milliseconds: 57);
    animation.advance(10);
    expect(cubit.state.moveCount, 4);
    expect(cubit.state.isSolved, isTrue);
    expect(cubit.state.timerRunning, isFalse);
    expect(cubit.state.elapsed, const Duration(milliseconds: 1177));
    expect(userMoves, 5);
    cubit.undo();
    animation.advance(1);
    cubit.redo();
    animation.advance(1);
    animation.enqueueAll([up, up.inverse]);
    animation.advance(1);
    expect(solves, [const Duration(milliseconds: 1177)]);
    expect(userMoves, 7);
  });

  test('gesture previews and cancelled turns leave the timer armed', () {
    cubit.scramble(length: 2, random: Random(3));
    animation.advance(1);
    expect(animation.beginGesture(directMove: right), isTrue);
    animation.previewGesture(0.2);
    animation.finishGesture();
    animation.advance(1);
    expect(cubit.state.awaitingFirstMove, isTrue);
    expect(cubit.state.timerRunning, isFalse);
    animation.enqueue(up);
    animation.advance(0.01);
    animation.cancelActive();
    expect(cubit.state.awaitingFirstMove, isTrue);
    expect(cubit.state.timerRunning, isFalse);
    expect(userMoves, 0);
    expect(animation.beginGesture(directMove: right), isTrue);
    animation.previewGesture(-0.8);
    expect(cubit.state.timerRunning, isFalse);
    animation.finishGesture();
    expect(cubit.state.timerRunning, isTrue);
    animation.forceMode(CubeInteractionMode.orbit);
    expect(animation.mode, CubeInteractionMode.orbit);
    animation.advance(1);
    expect(cubit.state.history.last, right.inverse);
    expect(cubit.state.moveCount, 1);
    expect(userMoves, 1);
  });

  test('undoing the scramble invalidates timing and respects a new branch', () {
    cubit.scramble(length: 2, random: Random(5));
    animation.advance(1);
    final first = cubit.state.history.first;
    cubit.undo();
    animation.advance(1);
    expect(cubit.state.moveCount, 0);
    expect(cubit.state.awaitingFirstMove, isFalse);
    animation.enqueue(first.inverse);
    animation.advance(1);
    expect(cubit.state.isSolved, isTrue);
    expect(cubit.state.canRedo, isFalse);
    expect(cubit.state.moveCount, 1);
    expect(userMoves, 1);
    expect(solves, isEmpty);
  });

  test('interrupted scrambles never arm a timed attempt', () {
    cubit.scramble(length: 4, random: Random(17));
    animation.advance(0.1);
    animation.clearPending();
    animation.advance(1);
    expect(cubit.state.history, hasLength(1));
    expect(cubit.state.scrambleNotation, isEmpty);
    expect(cubit.state.awaitingFirstMove, isFalse);
    expect(cubit.state.moveCount, 0);
    animation.enqueue(cubit.state.history.single.inverse);
    animation.advance(1);
    expect(userMoves, 1);
    expect(solves, isEmpty);
  });

  test('reset and replacement scrambles clear timed sessions and work', () {
    cubit.scramble(length: 2, random: Random(41));
    animation.advance(1);
    animation.enqueue(right);
    animation.advance(1);
    expect(cubit.state.timerRunning, isTrue);
    cubit.scramble(length: 3, random: Random(43));
    expect(cubit.state.timerRunning, isFalse);
    expect(cubit.state.elapsed, Duration.zero);
    expect(cubit.state.moveCount, 0);
    animation.advance(2);
    animation.enqueueAll([right, up]);
    animation.advance(0.1);
    cubit.reset();
    expect(cubit.state.timerRunning, isFalse);
    expect(cubit.state.elapsed, Duration.zero);
    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.isSolved, isTrue);
    expect(cubit.state.history, isEmpty);
    expect(cubit.state.scrambleNotation, isEmpty);
    expect(solves, isEmpty);
  });

  testWidgets('renderer failure and close release active timers', (
    tester,
  ) async {
    cubit.scramble(length: 2, random: Random(7));
    animation.advance(1);
    animation.enqueue(up);
    expect(cubit.state.timerRunning, isTrue);
    cubit.reportRenderFailure(StateError('failure'), StackTrace.current);
    expect(cubit.state.status, SimulatorStatus.failure);
    expect(cubit.state.timerRunning, isFalse);
    expect(cubit.renderer, isNull);
    expect(cubit.animation, isNull);
    await cubit.retry();
    expect(cubit.state.history, isEmpty);
    cubit.scramble(length: 3, random: Random(13));
    cubit.animation!.advance(2);
    cubit.animation!.enqueue(up);
    expect(cubit.state.timerRunning, isTrue);
    await cubit.close();
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.renderer, isNull);
    expect(cubit.animation, isNull);
    expect(tester.takeException(), isNull);
  });
}
