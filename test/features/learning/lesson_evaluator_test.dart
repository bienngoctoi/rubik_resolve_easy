import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/learning/domain/learning_lesson.dart';
import 'package:rubik_resolve_easy/features/learning/domain/lesson_evaluator.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_move_parser.dart';

void main() {
  const evaluator = LessonEvaluator();
  const parser = CubeMoveParser();
  final solved = CubeState.solved();
  CubeState apply(String notation) =>
      const CubeEngine().applySequence(solved, parser.parse(notation));

  test('a white cross needs aligned side colors', () {
    for (final turn in ['F', 'U']) {
      final check = evaluator.evaluate(apply(turn), LessonGoal.whiteCross);
      expect(check.status, CheckpointStatus.incorrectPosition);
      expect(check.hint, isNotEmpty);
    }
    expect(
      evaluator.evaluate(apply('D'), LessonGoal.whiteCross).completed,
      isTrue,
    );
  });

  test('a white corner insertion can leave a correct cross', () {
    final cube = apply("R' D R");
    expect(evaluator.evaluate(cube, LessonGoal.whiteCross).completed, isTrue);
    expect(evaluator.evaluate(cube, LessonGoal.firstLayer).completed, isFalse);
  });

  test('a last layer turn preserves orientation but misplaces corners', () {
    final cube = apply('D');
    for (final goal in LessonGoal.values.take(5)) {
      expect(evaluator.evaluate(cube, goal).completed, isTrue);
    }
    expect(
      evaluator.evaluate(cube, LessonGoal.solved).unmet,
      LessonGoal.yellowCorners,
    );
    expect(evaluator.evaluate(solved, LessonGoal.solved).completed, isTrue);
    expect(
      evaluator.evaluate(apply('U'), LessonGoal.yellowFace).unmet,
      LessonGoal.whiteCross,
    );
  });

  test('exact match distinguishes states accepted by a partial goal', () {
    expect(evaluator.exact(apply('U U U U'), solved).completed, isTrue);
    expect(
      evaluator.exact(apply('D'), solved).status,
      CheckpointStatus.incomplete,
    );
  });

  test('yellow frame rolls around F and is its own inverse', () {
    final moves = parser.parse("U D2 L' R F B'");
    final mapped = moves.map(LessonFrame.yellowUp.convert);
    expect(parser.format(mapped), "D U2 R' L F B'");
    expect(mapped.map(LessonFrame.yellowUp.convert), moves);
  });
}
