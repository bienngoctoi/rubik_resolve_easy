import '../../../simulator/domain/models/cube_state.dart';
import '../../../simulator/domain/services/cube_history.dart';
import '../../domain/learning_lesson.dart';
import '../../domain/lesson_evaluator.dart';

final class LearningState {
  const LearningState({
    required this.lesson,
    required this.stepIndex,
    required this.history,
    required this.result,
    this.ready = false,
    this.busy = false,
    this.showHint = false,
    this.checked = false,
    this.error,
    this.demo = false,
    this.playing = false,
    this.paused = false,
    this.reversing = false,
    this.speed = 1,
  });

  final LearningLesson lesson;
  final int stepIndex;
  final CubeHistory history;
  final CheckpointResult result;
  final bool ready;
  final bool busy;
  final bool showHint;
  final bool checked;
  final String? error;
  final bool demo;
  final bool playing;
  final bool paused;
  final bool reversing;
  final double speed;

  int get played => history.moves.length;
  bool get finished => demo && played == step.algorithm.length && !busy;
  bool get canStep => demo && ready && (!busy || paused);
  int get cursor =>
      (played - (reversing ? 1 : 0)).clamp(0, step.algorithm.length - 1);

  LearningStep get step => lesson.steps[stepIndex];
  CubeState get cubeState => history.state;
  bool get canAct => ready && !busy;
  bool get lastStep => stepIndex == lesson.steps.length - 1;
  bool get complete => !demo && result.completed && canAct;

  int? get suggestedIndex {
    if (demo) return finished ? null : cursor;
    if (result.completed || played >= step.algorithm.length) return null;
    for (var index = 0; index < played; index++) {
      if (history.moves[index] != step.engineMoves[index]) return null;
    }
    return played;
  }
}
