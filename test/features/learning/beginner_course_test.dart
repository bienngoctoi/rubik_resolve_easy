import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/learning/data/beginner_course.dart';
import 'package:rubik_resolve_easy/features/learning/domain/learning_engine.dart';
import 'package:rubik_resolve_easy/features/learning/domain/lesson_evaluator.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_color.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/grid_position.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

void main() {
  const engine = CubeEngine();
  const learning = LearningEngine();
  const evaluator = LessonEvaluator();
  final lessons = beginnerCourse;
  test('seven distinct lessons in prerequisite order', () {
    expect(lessons, hasLength(7));
    expect(lessons.map((item) => item.id).toSet(), hasLength(7));
    expect(lessons.map((item) => item.goal), LessonGoal.values);
    String? previous;
    for (final lesson in lessons) {
      expect(lesson.prerequisite, previous);
      expect(lesson.minutes, isPositive);
      expect(lesson.steps.length, greaterThanOrEqualTo(2));
      previous = lesson.id;
    }
  });

  for (final (index, lesson) in lessons.indexed) {
    test('valid setups, algorithms and endpoints for ${lesson.title}', () {
      learning.verify(lesson);
      for (final step in lesson.steps) {
        expect(const CubeMoveParser().parse(step.notation), step.algorithm);
        expect(step.explanations, hasLength(step.algorithm.length));
        expect(step.explanations.every((reason) => reason.isNotEmpty), isTrue);
        expect(step.hint, isNotEmpty);
        expect(learning.check(step, step.setup).unmet, lesson.goal);
        var state = step.setup;
        for (final move in step.engineMoves) {
          state = engine.apply(state, move);
          expect(const CubeValidator().validate(state).errors, isEmpty);
        }
        expect(learning.check(step, state).completed, isTrue);
        if (index < lessons.length - 1) {
          final next = lessons[index + 1];
          expect(state, next.steps.first.setup);
          expect(evaluator.evaluate(state, next.goal).completed, isFalse);
        } else {
          expect(state.isSolved, isTrue);
        }
      }
    });
  }

  CubeState setup(int lesson, int step) =>
      lessons[lesson - 1].steps[step - 1].setup;
  CubeColor? sticker(
    CubeState state,
    int horizontal,
    int depth, [
    CubeFace face = CubeFace.down,
  ]) => state.cubies
      .singleWhere(
        (piece) => piece.position == GridPosition(horizontal, -1, depth),
      )
      .worldStickers[face];

  test(
    'the white edges and corner drills start below their matching centers',
    () {
      expect(sticker(setup(1, 1), 0, 1), CubeColor.white);
      expect(sticker(setup(1, 2), 0, 1, CubeFace.front), CubeColor.red);
      expect(
        setup(1, 3).cubies.where(
          (piece) =>
              piece.worldStickers.length == 2 &&
              piece.worldStickers[CubeFace.down] == CubeColor.white,
        ),
        hasLength(4),
      );
      expect(sticker(setup(2, 1), 1, 1, CubeFace.right), CubeColor.white);
      expect(sticker(setup(2, 2), -1, 1, CubeFace.left), CubeColor.white);
    },
  );
  test(
    'both middle insertion pieces line up with green and the correct side',
    () {
      for (final step in [1, 2]) {
        expect(sticker(setup(3, step), 0, 1, CubeFace.front), CubeColor.green);
        expect(
          sticker(setup(3, step), 0, 1),
          step == 1 ? CubeColor.red : CubeColor.orange,
        );
      }
    },
  );
  test('yellow edge patterns agree with the line, L, and dot instructions', () {
    Set<(int, int)> pattern(CubeState cube) => {
      for (final piece in cube.cubies)
        if (piece.worldStickers.length == 2 &&
            piece.worldStickers[CubeFace.down] == CubeColor.yellow)
          (-piece.position.x, piece.position.z),
    };
    expect(pattern(setup(4, 1)), {(-1, 0), (1, 0)});
    expect(pattern(setup(4, 2)), {(-1, 0), (0, -1)});
    expect(pattern(setup(4, 3)), isEmpty);
    final moves = lessons[3].steps.last.engineMoves;
    expect(pattern(engine.applySequence(setup(4, 3), moves.take(6))), {
      (0, 1),
      (0, -1),
    });
    expect(
      pattern(engine.applySequence(setup(4, 3), moves.take(7))),
      pattern(setup(4, 1)),
    );
    expect(
      evaluator.evaluate(setup(4, 1), LessonGoal.yellowCross).status,
      CheckpointStatus.incorrectOrientation,
    );
  });
  test('Sune and anti-Sune have the stated corner orientations', () {
    expect(sticker(setup(5, 1), 1, 1), CubeColor.yellow);
    expect(sticker(setup(5, 1), -1, 1, CubeFace.front), CubeColor.yellow);
    expect(sticker(setup(5, 2), -1, -1), CubeColor.yellow);
    for (final step in [1, 2]) {
      expect(
        setup(5, step).cubies.where(
          (piece) => piece.worldStickers[CubeFace.down] == CubeColor.yellow,
        ),
        hasLength(6),
      );
    }
  });
  test('T/Y swap the stated corners and both U perms hold the blue edge', () {
    for (final step in [1, 2]) {
      final swapped = setup(6, step).cubies.where(
        (piece) =>
            piece.worldStickers.length == 3 &&
            piece.definition.position != piece.position,
      );
      expect(
        swapped.map((piece) => (-piece.position.x, piece.position.z)).toSet(),
        {(1, 1), (step == 1 ? 1 : -1, -1)},
      );
      final edges = setup(
        7,
        step,
      ).cubies.where((piece) => piece.definition.position != piece.position);
      expect(edges, hasLength(3));
      expect(sticker(setup(7, step), 0, -1, CubeFace.back), CubeColor.blue);
    }
  });
}
