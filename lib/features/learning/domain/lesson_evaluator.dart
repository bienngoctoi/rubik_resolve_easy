import '../../simulator/domain/models/cube_color.dart';
import '../../simulator/domain/models/cube_face.dart';
import '../../simulator/domain/models/cube_state.dart';
import '../../simulator/domain/models/cubie_state.dart';

enum LessonGoal {
  whiteCross('Match the four white edges to their side centers.'),
  firstLayer('Match all four white corners to both side centers.'),
  firstTwoLayers('Solve both rows below the yellow layer.'),
  yellowCross('Face all four yellow edges toward the yellow center.'),
  yellowFace('Turn all four yellow corners yellow-side up.'),
  yellowCorners('Match each yellow corner to both side centers.'),
  solved('Line up the last four edges with their centers.');

  const LessonGoal(this.objective);
  final String objective;
}

enum CheckpointStatus {
  completed,
  incomplete,
  incorrectOrientation,
  incorrectPosition,
}

final class CheckpointResult {
  const CheckpointResult(this.status, {this.unmet, this.hint});
  final CheckpointStatus status;
  final LessonGoal? unmet;
  final String? hint;
  bool get completed => status == CheckpointStatus.completed;
}

final class LessonEvaluator {
  const LessonEvaluator();

  CheckpointResult exact(CubeState state, CubeState target) => state == target
      ? _success
      : const CheckpointResult(
          CheckpointStatus.incomplete,
          hint: 'Compare the cube with the target pose.',
        );

  static const _success = CheckpointResult(CheckpointStatus.completed);

  CheckpointResult evaluate(CubeState state, LessonGoal goal) {
    for (final requirement in LessonGoal.values.take(goal.index + 1)) {
      final status = _check(state, requirement);
      if (status != CheckpointStatus.completed) {
        return CheckpointResult(
          status,
          unmet: requirement,
          hint: requirement.objective,
        );
      }
    }
    return _success;
  }

  CheckpointStatus _check(CubeState state, LessonGoal goal) {
    if (goal == LessonGoal.solved) {
      return state.isSolved
          ? CheckpointStatus.completed
          : CheckpointStatus.incorrectPosition;
    }
    final orientationOnly =
        goal == LessonGoal.yellowCross || goal == LessonGoal.yellowFace;
    for (final piece in state.cubies.where((piece) => _required(piece, goal))) {
      if (orientationOnly) {
        if (piece.worldStickers[CubeFace.down] != CubeColor.yellow) {
          return CheckpointStatus.incorrectOrientation;
        }
      } else if (piece.position != piece.definition.position) {
        return CheckpointStatus.incorrectPosition;
      } else if (piece.worldStickers.entries.any(
        (entry) => entry.key.solvedColor != entry.value,
      )) {
        return CheckpointStatus.incorrectOrientation;
      }
    }
    return CheckpointStatus.completed;
  }

  bool _required(CubieState piece, LessonGoal goal) {
    final home = piece.definition.position;
    final count = piece.definition.stickers.length;
    return switch (goal) {
      LessonGoal.whiteCross => home.y == 1 && count == 2,
      LessonGoal.firstLayer => home.y == 1 && count == 3,
      LessonGoal.firstTwoLayers => home.y == 0 && count == 2,
      LessonGoal.yellowCross => home.y == -1 && count == 2,
      LessonGoal.yellowFace ||
      LessonGoal.yellowCorners => home.y == -1 && count == 3,
      LessonGoal.solved => true,
    };
  }
}
