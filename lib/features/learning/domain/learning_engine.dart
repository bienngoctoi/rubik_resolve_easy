import '../../simulator/domain/models/cube_state.dart';
import '../../simulator/domain/services/cube_engine.dart';
import '../../simulator/domain/services/cube_validator.dart';
import 'learning_lesson.dart';
import 'lesson_evaluator.dart';

final class LearningEngine {
  const LearningEngine();
  static const _evaluator = LessonEvaluator();

  CheckpointResult check(LearningStep step, CubeState state) =>
      _evaluator.evaluate(state, step.checkpoint);

  void verify(LearningLesson lesson) {
    final goal = lesson.goal;
    for (final step in lesson.steps) {
      const validator = CubeValidator();
      validator.requireValid(step.setup);
      final result = const CubeEngine().applySequence(
        step.setup,
        step.engineMoves,
      );
      validator.requireValid(result);
      if (step.engineMoves.isEmpty ||
          check(step, step.setup).completed ||
          !check(step, result).completed ||
          (goal.index > 0 &&
              !_evaluator
                  .evaluate(step.setup, LessonGoal.values[goal.index - 1])
                  .completed)) {
        throw StateError('Invalid exercise in ${lesson.id} / ${step.title}');
      }
    }
    if (lesson.steps.isEmpty || lesson.steps.last.checkpoint != goal) {
      throw StateError('Missing final checkpoint for ${lesson.id}');
    }
  }
}
