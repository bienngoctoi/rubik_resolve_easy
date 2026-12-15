import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/services/cube_engine.dart';
import '../../domain/services/cube_history.dart';
import '../../domain/services/cube_scrambler.dart';

/// The small rendering boundary keeps queue/history tests independent of GPU.
abstract interface class CubeAnimationTarget {
  void synchronize(CubeState state);
  void previewTurn(CubeState before, CubeMove move, double angleRadians);
  bool matches(CubeState state);
}

enum CubeInteractionMode { auto, orbit, turn }

class _Turn {
  _Turn({
    required this.before,
    required this.after,
    required this.move,
    required this.duration,
    this.startFraction = 0,
    this.endFraction = 1,
  });

  final CubeState before;
  final CubeHistory after;
  final CubeMove move;
  final double duration;
  final double startFraction;
  final double endFraction;
  double elapsed = 0;
}

/// Serializes atomic moves. Logical state commits only after the exact final
/// render transforms have been assigned and verified. No wall-clock timers:
/// the viewport supplies foreground frame time, so backgrounding pauses turns.
class CubeAnimationController extends ChangeNotifier {
  CubeAnimationController({
    required this._target,
    CubeEngine engine = const CubeEngine(),
    Duration quarterTurnDuration = const Duration(milliseconds: 240),
  }) : _history = CubeHistory(engine: engine) {
    this.quarterTurnDuration = quarterTurnDuration;
    _target.synchronize(cubeState);
    if (!_target.matches(cubeState)) {
      throw StateError('Renderer does not match the initial cube state.');
    }
  }

  final CubeAnimationTarget _target;
  final Queue<CubeMove> _pending = Queue();
  CubeHistory _history;
  late Duration _quarterTurnDuration;
  _Turn? _turn;
  CubeFace? _gestureFace;
  double _gestureFraction = 0;
  bool _disposed = false;
  bool _faulted = false;
  String? _error;
  CubeFace _selectedFace = CubeFace.front;
  CubeInteractionMode _mode = CubeInteractionMode.auto;
  String _scrambleNotation = '';

  CubeState get cubeState => _history.state;
  List<CubeMove> get history => _history.moves;
  String get historyNotation => _history.notation;
  int get redoCount => _history.redoCount;
  int get pendingCount => _pending.length;
  bool get isAnimating => _turn != null;
  bool get isGesturing => _gestureFace != null;
  bool get isBusy => isAnimating || isGesturing || _pending.isNotEmpty;
  bool get hasWork => isAnimating || _pending.isNotEmpty;
  bool get canUndo =>
      !_disposed && !_faulted && !isBusy && _history.undoMove != null;
  bool get canRedo =>
      !_disposed && !_faulted && !isBusy && _history.redoMove != null;
  CubeFace get selectedFace => _selectedFace;
  CubeInteractionMode get mode => _mode;
  bool get turnMode => _mode == CubeInteractionMode.turn;
  CubeMove? get gestureMove => _gestureFace == null
      ? null
      : CubeMove(_gestureFace!, _gestureFraction < 0 ? 3 : 1);
  String get scrambleNotation => _scrambleNotation;
  String? get error => _error;
  bool get isFaulted => _faulted;

  Duration get quarterTurnDuration => _quarterTurnDuration;
  set quarterTurnDuration(Duration value) {
    if (value.inMicroseconds <= 0) {
      throw ArgumentError.value(
        value,
        'quarterTurnDuration',
        'Must be positive',
      );
    }
    _quarterTurnDuration = value;
  }

  void selectFace(CubeFace face) {
    if (_disposed || isBusy) return;
    _selectedFace = face;
    notifyListeners();
  }

  void setTurnMode(bool value) =>
      setMode(value ? CubeInteractionMode.turn : CubeInteractionMode.orbit);

  void setMode(CubeInteractionMode mode) {
    if (_disposed || isBusy) return;
    _mode = mode;
    notifyListeners();
  }

  void enqueue(CubeMove move) => enqueueAll([move]);

  void enqueueAll(Iterable<CubeMove> moves) {
    if (_disposed || _faulted || isGesturing) return;
    final sequence = List<CubeMove>.of(moves);
    if (sequence.isEmpty) return;
    _error = null;
    _pending.addAll(sequence);
    notifyListeners();
  }

  void scramble({int length = 20}) {
    if (_disposed || _faulted || isBusy) return;
    final scramble = const CubeScrambler().scramble(length: length);
    _scrambleNotation = scramble.notation;
    enqueueAll(scramble.moves);
  }

  void undo() {
    if (!canUndo) return;
    _start(_history.undoMove!, _history.undo());
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    _start(_history.redoMove!, _history.redo());
    notifyListeners();
  }

  void clearPending() {
    if (_disposed) return;
    _pending.clear();
    notifyListeners();
  }

  /// Rolls back an unfinished gesture/turn. Completed moves remain committed.
  void cancelActive() {
    if (_disposed) return;
    _pending.clear();
    _turn = null;
    _gestureFace = null;
    _gestureFraction = 0;
    _restore(cubeState);
    notifyListeners();
  }

  void reset() {
    if (_disposed) return;
    _pending.clear();
    _turn = null;
    _gestureFace = null;
    _gestureFraction = 0;
    final solved = _history.reset();
    if (_restore(solved.state)) {
      _history = solved;
      _scrambleNotation = '';
      _error = null;
    }
    notifyListeners();
  }

  bool beginGesture({CubeMove? directMove}) {
    if (_disposed || _faulted || isBusy) return false;
    if (directMove == null) {
      if (!turnMode) return false;
    } else {
      if (_mode != CubeInteractionMode.auto || directMove.turns == 2) {
        return false;
      }
      _selectedFace = directMove.face;
    }
    _gestureFace = _selectedFace;
    _gestureFraction = 0;
    _error = null;
    notifyListeners();
    return true;
  }

  void previewGesture(double quarterTurns) {
    final face = _gestureFace;
    if (_disposed || face == null || !quarterTurns.isFinite) return;
    _gestureFraction = quarterTurns.clamp(-1.0, 1.0);
    try {
      final move = CubeMove(face);
      _target.previewTurn(cubeState, move, move.radians * _gestureFraction);
    } catch (error) {
      _fail(error);
    }
    notifyListeners();
  }

  void finishGesture({bool cancel = false}) {
    final face = _gestureFace;
    if (_disposed || face == null) return;
    final fraction = _gestureFraction;
    _gestureFace = null;
    _gestureFraction = 0;
    final commit = !cancel && fraction.abs() >= 0.35;
    final move = CubeMove(face, commit && fraction < 0 ? 3 : 1);
    final start = commit ? fraction.abs() : fraction;
    final end = commit ? 1.0 : 0.0;
    if ((end - start).abs() < 0.000001) {
      if (commit) {
        _start(move);
        advance(_secondsPerQuarter);
      } else {
        _restore(cubeState);
      }
    } else {
      _turn = _Turn(
        before: cubeState,
        after: commit ? _history.apply(move) : _history,
        move: move,
        duration: math.max(0.06, _secondsPerQuarter * (end - start).abs()),
        startFraction: start,
        endFraction: end,
      );
    }
    notifyListeners();
  }

  double get _secondsPerQuarter =>
      _quarterTurnDuration.inMicroseconds / Duration.microsecondsPerSecond;

  void _start(CubeMove move, [CubeHistory? proposed]) {
    _error = null;
    _turn = _Turn(
      before: cubeState,
      after: proposed ?? _history.apply(move),
      move: move,
      duration: _secondsPerQuarter * (move.turns == 2 ? 1.5 : 1),
    );
  }

  /// Consumes leftover frame time in queue order. UI caps long frame deltas;
  /// tests may advance a whole sequence without involving wall-clock timers.
  bool advance(double seconds) {
    if (_disposed || _faulted || !seconds.isFinite || seconds <= 0) {
      return false;
    }
    var remaining = seconds;
    var changed = false;
    while (remaining > 0 && hasWork) {
      if (_turn == null) {
        _start(_pending.removeFirst());
      }
      final turn = _turn!;
      final consumed = math.min(remaining, turn.duration - turn.elapsed);
      remaining -= consumed;
      turn.elapsed += consumed;
      final progress = (turn.elapsed / turn.duration).clamp(0.0, 1.0);
      final eased = progress * progress * (3 - 2 * progress);
      final fraction =
          turn.startFraction + (turn.endFraction - turn.startFraction) * eased;
      try {
        _target.previewTurn(
          turn.before,
          turn.move,
          turn.move.radians * fraction,
        );
        if (progress >= 1) {
          _target.synchronize(turn.after.state);
          if (!_target.matches(turn.after.state)) {
            throw StateError(
              'Final render transform does not match cube state.',
            );
          }
          _history = turn.after;
          _turn = null;
        }
      } catch (error) {
        _fail(error);
      }
      changed = true;
    }
    if (changed) notifyListeners();
    return changed;
  }

  void _fail(Object error) {
    _pending.clear();
    _turn = null;
    _gestureFace = null;
    _gestureFraction = 0;
    if (_restore(cubeState)) {
      _error = 'The turn was cancelled. Reset the cube if it cannot continue.';
    }
    debugPrint('Cube animation failed: $error');
  }

  bool _restore(CubeState state) {
    try {
      _target.synchronize(state);
      if (!_target.matches(state)) throw StateError('Cube restore failed');
      _faulted = false;
      return true;
    } catch (error) {
      _faulted = true;
      _error = 'The cube could not be restored. Please reopen the 3D view.';
      debugPrint('Cube restore failed: $error');
      return false;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    cancelActive();
    _disposed = true;
    super.dispose();
  }
}
