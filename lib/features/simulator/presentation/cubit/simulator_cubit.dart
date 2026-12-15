import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../controllers/cube_animation_controller.dart';
import '../rendering/cube_renderer.dart';
import 'simulator_state.dart';

export 'simulator_state.dart';

class SimulatorCubit extends Cubit<SimulatorState> {
  SimulatorCubit(
    this._createRenderer, {
    this._onUserMove,
    this._onSolved,
    this._now,
  }) : super(const SimulatorState.loading());

  final Future<CubeRenderer> Function() _createRenderer;
  final void Function()? _onUserMove;
  final void Function(Duration)? _onSolved;
  final Duration Function()? _now;
  final _clock = Stopwatch();
  Timer? _timer;
  Duration _startedAt = Duration.zero;
  Duration _elapsed = Duration.zero;
  int _scrambleLength = 0;
  bool _awaitingCommit = false;
  CubeRenderer? _renderer;
  CubeAnimationController? _animation;
  bool _initializing = false;
  bool _directEnabled = true;
  int _request = 0;

  CubeRenderer? get renderer => _renderer;
  CubeAnimationController? get animation => _animation;
  Duration get _time => _now?.call() ?? _clock.elapsed;

  void scramble({int length = 20, math.Random? random}) =>
      _animation?.scramble(length: length, random: random);

  void reset() => _animation?.reset();
  void undo() => _animation?.undo();
  void redo() => _animation?.redo();

  void configureControls({
    required double speed,
    required bool direct,
    required bool manual,
  }) {
    final controller = _animation;
    if (controller == null) return;
    controller.quarterTurnDuration = Duration(
      microseconds: (240000 / speed).round(),
    );
    if (!direct) {
      controller.forceMode(CubeInteractionMode.orbit);
    } else if (!manual || !_directEnabled) {
      controller.forceMode(CubeInteractionMode.auto);
    }
    _directEnabled = direct;
  }

  Future<void> initialize() async {
    if (isClosed || _initializing || state.status == SimulatorStatus.ready) {
      return;
    }
    final request = ++_request;
    _initializing = true;
    emit(const SimulatorState.loading());
    try {
      final renderer = await _createRenderer();
      if (isClosed || request != _request) {
        renderer.dispose();
        return;
      }
      _renderer = renderer;
      _animation = CubeAnimationController(
        target: renderer,
        onMoveCommitted: _onMoveCommitted,
      )..addListener(_onAnimationChanged);
      _publish();
    } catch (error, stackTrace) {
      if (!isClosed && request == _request) {
        _releaseRenderer();
        addError(error, stackTrace);
        emit(
          const SimulatorState.failure(
            'We couldn’t open your cube. Please try again.',
          ),
        );
      }
    } finally {
      if (request == _request) _initializing = false;
    }
  }

  Future<void> retry() => initialize();

  void _onMoveCommitted(CubeMoveSource source) {
    final controller = _animation!;
    final length = controller.history.length;
    switch (source) {
      case CubeMoveSource.scramble:
        _scrambleLength = length;
        _awaitingCommit =
            !controller.isScrambling &&
            controller.scrambleNotation.isNotEmpty &&
            !controller.cubeState.isSolved;
      case CubeMoveSource.manual:
        _scrambleLength = math.min(_scrambleLength, length - 1);
        if (_awaitingCommit) {
          _startTimer();
          _awaitingCommit = false;
        }
      case CubeMoveSource.undo:
      case CubeMoveSource.redo:
        if (length < _scrambleLength) _resetTimer();
    }
    final solved = _timer != null && controller.cubeState.isSolved;
    if (solved) _stopTimer();
    _publish();
    if (source == CubeMoveSource.manual) {
      _onUserMove?.call();
      if (solved) _onSolved?.call(_elapsed);
    }
  }

  void _onAnimationChanged() {
    final controller = _animation!;
    if (controller.history.isEmpty && controller.redoCount == 0) {
      _scrambleLength = 0;
      _resetTimer();
    } else if (_awaitingCommit) {
      if (controller.hasManualTurn) {
        _startTimer();
      } else if (_timer != null) {
        _resetTimer();
        _awaitingCommit = true;
      }
    }
    _publish();
  }

  void _startTimer() {
    if (_timer != null) return;
    _clock.start();
    _startedAt = _time;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _elapsed = _time - _startedAt;
      _publish();
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    _elapsed = _time - _startedAt;
  }

  void _resetTimer() {
    if (_timer != null) _stopTimer();
    _elapsed = Duration.zero;
    _awaitingCommit = false;
  }

  void _publish() {
    final controller = _animation;
    if (isClosed || controller == null) return;
    final running = _timer != null;
    final awaiting = _awaitingCommit && !running;
    if (state.status == SimulatorStatus.ready &&
        identical(state.cubeState, controller.cubeState) &&
        state.isBusy == controller.isBusy &&
        state.mode == controller.mode &&
        state.isScrambling == controller.isScrambling &&
        state.pendingCount == controller.pendingCount &&
        state.error == controller.error &&
        state.scrambleNotation == controller.scrambleNotation &&
        state.timerRunning == running &&
        state.awaitingFirstMove == awaiting &&
        state.elapsed == _elapsed) {
      return;
    }
    emit(
      SimulatorState(
        status: SimulatorStatus.ready,
        committed: controller.committedHistory,
        moveCount: math.max(0, controller.history.length - _scrambleLength),
        isScrambling: controller.isScrambling,
        isBusy: controller.isBusy,
        mode: controller.mode,
        canUndo: controller.canUndo,
        canRedo: controller.canRedo,
        pendingCount: controller.pendingCount,
        scrambleNotation: controller.scrambleNotation,
        error: controller.error,
        elapsed: _elapsed,
        timerRunning: running,
        awaitingFirstMove: awaiting,
      ),
    );
  }

  void reportRenderFailure(Object error, StackTrace stackTrace) {
    if (isClosed || state.status != SimulatorStatus.ready) return;
    _request++;
    _releaseRenderer();
    addError(error, stackTrace);
    emit(
      const SimulatorState.failure(
        'We couldn’t display your cube. Please try again.',
      ),
    );
  }

  @override
  Future<void> close() {
    _request++;
    _releaseRenderer();
    return super.close();
  }

  void _releaseRenderer() {
    _resetTimer();
    _scrambleLength = 0;
    _animation?.removeListener(_onAnimationChanged);
    _animation?.dispose();
    _animation = null;
    _renderer?.dispose();
    _renderer = null;
  }
}
