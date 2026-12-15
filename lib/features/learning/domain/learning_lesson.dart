import '../../simulator/domain/models/cube_face.dart';
import '../../simulator/domain/models/cube_move.dart';
import '../../simulator/domain/models/cube_state.dart';
import '../../simulator/domain/services/cube_engine.dart';
import '../../simulator/domain/services/cube_move_parser.dart';

import 'lesson_evaluator.dart';

enum LessonFrame {
  whiteUp,
  yellowUp;

  CubeFace face(CubeFace face) {
    if (this == whiteUp) return face;
    return switch (face) {
      CubeFace.up => CubeFace.down,
      CubeFace.down => CubeFace.up,
      CubeFace.right => CubeFace.left,
      CubeFace.left => CubeFace.right,
      CubeFace.front || CubeFace.back => face,
    };
  }

  CubeMove convert(CubeMove move) => CubeMove(face(move.face), move.turns);

  String get instruction => this == whiteUp
      ? 'White on top · Green in front · Red on the right'
      : 'Yellow on top · Green in front · Orange on the right';
}

final class LearningLesson {
  LearningLesson({
    required this.id,
    required this.title,
    required this.description,
    required this.minutes,
    required this.prerequisite,
    required this.frame,
    required this.goal,
    required Iterable<LearningStep> steps,
  }) : steps = List.unmodifiable(steps);

  final String id;
  final String title;
  final String description;
  final int minutes;
  final String? prerequisite;
  final LessonFrame frame;
  final LessonGoal goal;
  final List<LearningStep> steps;
  String get difficulty => 'Beginner';
}

final class LearningStep {
  LearningStep({
    required this.title,
    required this.instruction,
    required this.hint,
    required CubeState target,
    required this.checkpoint,
    required List<(String, String)> parts,
    required LessonFrame frame,
  }) {
    final turns = <CubeMove>[];
    final reasons = <String>[];
    for (final (notation, reason) in parts) {
      final moves = const CubeMoveParser().parse(notation);
      turns.addAll(moves);
      reasons.addAll(List.filled(moves.length, reason));
    }
    algorithm = List.unmodifiable(turns);
    engineMoves = List.unmodifiable(turns.map(frame.convert));
    const engine = CubeEngine();
    setup = engine.applySequence(target, engine.inverseSequence(engineMoves));
    explanations = List.unmodifiable(reasons);
  }

  final String title;
  final String instruction;
  final String hint;
  late final CubeState setup;
  final LessonGoal checkpoint;
  late final List<CubeMove> algorithm;
  late final List<CubeMove> engineMoves;
  late final List<String> explanations;
  String get notation => const CubeMoveParser().format(algorithm);
}
