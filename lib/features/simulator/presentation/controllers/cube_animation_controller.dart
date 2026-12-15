import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../../domain/models/cube_state.dart';
import '../../domain/services/cube_engine.dart';
import '../../domain/services/cube_scrambler.dart';

/// The small rendering boundary keeps queue/history tests independent of GPU.
abstract interface class CubeAnimationTarget {
  void synchronize(CubeState state);
  void previewTurn(CubeState before, CubeMove move, double angleRadians);
  bool matches(CubeState state);
}

enum _HistoryAction { append, undo, redo, none }

class _Turn {
  _Turn({
    required this.before,
    required this.after,
    required this.move,
    required this.action,
    required this.duration,
    this.startFraction = 0,
    this.endFraction = 1,
  });

  final CubeState before;
  final CubeState after;
  final CubeMove move;
  final _HistoryAction action;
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
    required CubeAnimationTarget target,
    CubeEngine engine = const CubeEngine(),
    Duration quarterTurnDuration = const Duration(milliseconds: 240),
  }) : this._(target, engine, quarterTurnDuration);

  CubeAnimationController._(
    this._target,
    this._engine,
    Duration quarterTurnDuration,
  ) {
    this.quarterTurnDuration = quarterTurnDuration;
    _target.synchronize(_cubeState);
    if (!_target.matches(_cubeState)) {
      throw StateError('Renderer does not match the initial cube state.');
    }
  }

  final CubeAnimationTarget _target;
  final CubeEngine _engine;
  final Queue<CubeMove> _pending = Queue();
  final List<CubeMove> _history = [];
  final List<CubeMove> _redo = [];
  CubeState _cubeState = CubeState.solved();
  late Duration _quarterTurnDuration;
  _Turn? _turn;
  CubeFace? _gestureFace;
  double _gestureFraction = 0;
  bool _disposed = false;
  bool _faulted = false;
  String? _error;
  CubeFace _selectedFace = CubeFace.front;
  bool _turnMode = false;
  String _scrambleNotation = '';

  CubeState get cubeState => _cubeState;
  List<CubeMove> get history => List.unmodifiable(_history);
  int get redoCount => _redo.length;
  int get pendingCount => _pending.length;
  bool get isAnimating => _turn != null;
  bool get isGesturing => _gestureFace != null;
  bool get isBusy => isAnimating || isGesturing || _pending.isNotEmpty;
  bool get hasWork => isAnimating || _pending.isNotEmpty;
  bool get canUndo => !_disposed && !_faulted && !isBusy && _history.isNotEmpty;
  bool get canRedo => !_disposed && !_faulted && !isBusy && _redo.isNotEmpty;
  CubeFace get selectedFace => _selectedFace;
  bool get turnMode => _turnMode;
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

  void setTurnMode(bool value) {
    if (_disposed || isBusy) return;
    _turnMode = value;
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
    final moves = CubeScrambler().generate(length: length);
    _scrambleNotation = moves.map((move) => move.notation).join(' ');
    enqueueAll(moves);
  }

  void undo() {
    if (!canUndo) return;
    _start(_history.last.inverse, _HistoryAction.undo);
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    _start(_redo.last, _HistoryAction.redo);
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
    _restore(_cubeState);
    notifyListeners();
  }

  void reset() {
    if (_disposed) return;
    _pending.clear();
    _turn = null;
    _gestureFace = null;
    _gestureFraction = 0;
    final solved = CubeState.solved();
    if (_restore(solved)) {
      _cubeState = solved;
      _history.clear();
      _redo.clear();
      _scrambleNotation = '';
      _error = null;
    }
    notifyListeners();
  }

  bool beginGesture() {
    if (_disposed || _faulted || !_turnMode || isBusy) return false;
    _gestureFace = _selectedFace;
    _gestureFraction = 0;
    _error = null;
    notifyListeners();
    return true;
  }

  /// Positive horizontal drag previews clockwise as seen outside the selected
  /// face. This explicit mode avoids guessing a face from a 2D hit position.
  void previewGesture(double quarterTurns) {
    final face = _gestureFace;
    if (_disposed || face == null || !quarterTurns.isFinite) return;
    _gestureFraction = quarterTurns.clamp(-1.0, 1.0);
    try {
      final move = CubeMove(face);
      _target.previewTurn(_cubeState, move, move.radians * _gestureFraction);
    } catch (error) {
      _fail(error, _cubeState);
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
        _start(move, _HistoryAction.append);
        advance(_secondsPerQuarter);
      } else {
        _restore(_cubeState);
      }
    } else {
      _turn = _Turn(
        before: _cubeState,
        after: commit ? _engine.apply(_cubeState, move) : _cubeState,
        move: move,
        action: commit ? _HistoryAction.append : _HistoryAction.none,
        duration: math.max(0.06, _secondsPerQuarter * (end - start).abs()),
        startFraction: start,
        endFraction: end,
      );
    }
    notifyListeners();
  }

  double get _secondsPerQuarter =>
      _quarterTurnDuration.inMicroseconds / Duration.microsecondsPerSecond;

  void _start(CubeMove move, _HistoryAction action) {
    _turn = _Turn(
      before: _cubeState,
      after: _engine.apply(_cubeState, move),
      move: move,
      action: action,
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
        _start(_pending.removeFirst(), _HistoryAction.append);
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
          _target.synchronize(turn.after);
          if (!_target.matches(turn.after)) {
            throw StateError(
              'Final render transform does not match cube state.',
            );
          }
          _cubeState = turn.after;
          switch (turn.action) {
            case _HistoryAction.append:
              _history.add(turn.move);
              _redo.clear();
            case _HistoryAction.undo:
              _redo.add(_history.removeLast());
            case _HistoryAction.redo:
              _history.add(_redo.removeLast());
            case _HistoryAction.none:
              break;
          }
          _turn = null;
        }
      } catch (error) {
        _fail(error, turn.before);
      }
      changed = true;
    }
    if (changed) notifyListeners();
    return changed;
  }

  void _fail(Object error, CubeState before) {
    _pending.clear();
    _turn = null;
    _gestureFace = null;
    _gestureFraction = 0;
    _cubeState = before;
    if (_restore(before)) {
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
