import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/learning/data/beginner_course.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/course_cubit.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/learning_cubit.dart';
import 'package:rubik_resolve_easy/features/settings/settings_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';

void main() {
  late CourseCubit course;
  late SimulatorCubit simulator;
  late LearningCubit cubit;
  final first = beginnerCourse.first;

  setUp(() async {
    course = CourseCubit();
    simulator = SimulatorCubit(() async => CanvasCubeRenderer());
    await simulator.initialize();
    cubit = LearningCubit(simulator, course, first, const StudioSettings());
  });
  tearDown(() async {
    await cubit.close();
    await simulator.close();
    await course.close();
  });
  void play(CubeMove move) {
    cubit.turn(move);
    expect(cubit.state.busy, isTrue);
    simulator.animation!.advance(2);
    expect(cubit.state.busy, isFalse);
    expect(simulator.renderer!.matches(cubit.state.cubeState), isTrue);
  }

  test('setup and feedback, undo, retry and alternate solution', () {
    final start = first.steps.first.setup;
    expect(cubit.state.cubeState, start);
    expect(cubit.state.history.undoMove, isNull);
    cubit.nextStep();
    expect(cubit.state.stepIndex, 0);
    cubit.check();
    expect(cubit.state.checked, isTrue);
    cubit.toggleHint();
    expect(cubit.state.showHint, isTrue);
    play(CubeMove(CubeFace.up));
    expect(cubit.state.complete, isFalse);
    cubit.undo();
    simulator.animation!.advance(1);
    expect(cubit.state.cubeState, start);
    cubit.turn(CubeMove(CubeFace.left));
    simulator.animation!.advance(.1);
    cubit.reset();
    expect(cubit.state.showHint, isFalse);
    expect(cubit.state.cubeState, start);
    play(CubeMove(CubeFace.front));
    expect(course.state.stepIndex, 0);
    play(CubeMove(CubeFace.front));
    expect(cubit.state.complete, isTrue);
    expect(course.state.stepIndex, 1);
    cubit.nextStep();
    expect(cubit.state.stepIndex, 1);
    expect(cubit.state.history.moves, isEmpty);
  });

  test(
    'can finish all seven lessons from practice with no setup history',
    () async {
      for (final lesson in beginnerCourse) {
        await cubit.close();
        cubit = LearningCubit(
          simulator,
          course,
          lesson,
          const StudioSettings(),
        );
        for (final step in lesson.steps) {
          expect(cubit.state.step, same(step));
          expect(cubit.state.complete, isFalse);
          for (final move in step.algorithm) {
            play(move);
          }
          expect(cubit.state.complete, isTrue);
          cubit.nextStep();
        }
        expect(course.state.isCompleted(lesson), isTrue);
      }
      expect(course.state.fraction, 1);
    },
  );

  test('locked lessons cannot be started', () {
    expect(
      () => LearningCubit(
        simulator,
        course,
        beginnerCourse.last,
        const StudioSettings(),
      ),
      throwsStateError,
    );
  });

  group('demo', () {
    setUp(() async {
      await cubit.close();
      await course.completeStep(first, 0);
      await course.completeStep(first, 1);
      cubit = LearningCubit(simulator, course, first, const StudioSettings());
      cubit.setDemo(true);
    });

    test('pause freezes the turn and resume consumes the sequence once', () {
      final controller = simulator.animation!;
      final step = cubit.state.step;
      for (final speed in LearningCubit.speeds) {
        cubit.setSpeed(speed);
        expect(
          controller.quarterTurnDuration.inMicroseconds,
          (720000 / speed).round(),
        );
      }
      cubit.setSpeed(0);
      expect(cubit.state.speed, 2);
      cubit.play();
      cubit.play();
      cubit.nextMove();
      cubit.turn(CubeMove(CubeFace.left));
      expect(controller.pendingCount, step.engineMoves.length);
      controller.advance(.1);
      cubit.pause();
      expect(cubit.state.paused, isTrue);
      expect(controller.advance(100), isFalse);
      expect(cubit.state.cubeState, step.setup);
      cubit.play();
      controller.advance(100);
      expect(controller.history, step.engineMoves);
      expect(cubit.state.finished, isTrue);
      expect(cubit.state.result.completed, isTrue);
      expect(cubit.state.complete, isFalse);
      expect(course.state.completedCount, 0);
      expect(simulator.renderer!.matches(cubit.state.cubeState), isTrue);
      cubit.nextStep();
      expect(cubit.state.stepIndex, 2);
    });

    test(
      'single stepping, backward, interruption, restart and practice restore',
      () {
        final controller = simulator.animation!;
        cubit.setDemo(false);
        play(CubeMove(CubeFace.back));
        final practice = cubit.state.history;
        cubit.setDemo(true);
        final initial = cubit.state.cubeState;
        cubit.play();
        cubit.pause();
        cubit.nextMove();
        cubit.nextMove();
        controller.advance(100);
        expect(cubit.state.played, 1);
        final afterFirst = cubit.state.cubeState;
        cubit.play();
        controller.advance(.2);
        cubit.pause();
        cubit.nextMove();
        controller.advance(100);
        expect(cubit.state.played, 2);
        cubit.play();
        controller.advance(.1);
        cubit.pause();
        cubit.previousMove();
        cubit.previousMove();
        controller.advance(100);
        expect(cubit.state.cubeState, afterFirst);
        cubit.play();
        controller.advance(.1);
        cubit.reset();
        expect(cubit.state.cubeState, initial);
        expect(cubit.state.busy, isFalse);
        expect(cubit.state.played, 0);
        cubit.play();
        controller.advance(.5);
        cubit.setDemo(false);
        expect(cubit.state.history, same(practice));
        expect(controller.advance(100), isFalse);
        expect(controller.quarterTurnDuration.inMilliseconds, 240);
        expect(simulator.renderer!.matches(practice.state), isTrue);
        cubit.undo();
        controller.advance(1);
        expect(cubit.state.cubeState, initial);
      },
    );
  });
}
