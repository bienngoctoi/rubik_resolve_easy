import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/services/cube_history.dart';
import '../controllers/cube_animation_controller.dart';

enum SimulatorStatus { loading, ready, failure }

final class SimulatorState {
  const SimulatorState({
    required this.status,
    this.error,
    this._committed,
    this.moveCount = 0,
    this.isScrambling = false,
    this.isBusy = false,
    this.mode = CubeInteractionMode.auto,
    this.canUndo = false,
    this.canRedo = false,
    this.pendingCount = 0,
    this.scrambleNotation = '',
    this.elapsed = Duration.zero,
    this.timerRunning = false,
    this.awaitingFirstMove = false,
  });

  const SimulatorState.loading() : this(status: SimulatorStatus.loading);

  const SimulatorState.failure(String error)
    : this(status: SimulatorStatus.failure, error: error);

  static final _initial = CubeHistory();
  final CubeHistory? _committed;
  final SimulatorStatus status;
  final String? error;
  final int moveCount;
  final bool isScrambling;
  final bool isBusy;
  final CubeInteractionMode mode;
  final bool canUndo;
  final bool canRedo;
  final int pendingCount;
  final String scrambleNotation;
  final Duration elapsed;
  final bool timerRunning;
  final bool awaitingFirstMove;

  CubeState get cubeState => (_committed ?? _initial).state;
  bool get isSolved => cubeState.isSolved;
  List<CubeMove> get history => (_committed ?? _initial).moves;
}
