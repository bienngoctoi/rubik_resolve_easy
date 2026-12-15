import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../settings/settings_cubit.dart';
import '../../../simulator/domain/models/cube_move.dart';
import '../../../simulator/domain/services/cube_history.dart';
import '../../../simulator/presentation/controllers/cube_animation_controller.dart';
import '../../../simulator/presentation/cubit/simulator_cubit.dart';
import '../../domain/learning_engine.dart';
import '../../domain/learning_lesson.dart';
import 'course_cubit.dart';
import 'learning_state.dart';

export 'learning_state.dart';

final class LearningCubit extends Cubit<LearningState> {
  LearningCubit(this._simulator, this._course, this._lesson, this._settings)
    : super(_initial(_lesson, _course)) {
    _subscription = _simulator.stream.listen((_) => _attach());
    _attach();
  }

  static const _engine = LearningEngine();
  final SimulatorCubit _simulator;
  final CourseCubit _course;
  final LearningLesson _lesson;
  final StudioSettings _settings;
  late final StreamSubscription<SimulatorState> _subscription;
  CubeAnimationController? _controller;
  late int _index = state.stepIndex;
  bool _hint = false;
  bool _checked = false;
  CubeHistory? _practice;
  bool get _demo => _practice != null;
  bool _playing = false;
  bool _reversing = false;
  double _speed = 1;
  static const speeds = [0.5, 1.0, 1.5, 2.0];

  static LearningState _initial(LearningLesson lesson, CourseCubit course) {
    if (!course.state.isUnlocked(lesson)) throw StateError('Lesson locked');
    final index = course.state.isCompleted(lesson) ? 0 : course.state.stepIndex;
    final step = lesson.steps[index];
    return LearningState(
      lesson: lesson,
      stepIndex: index,
      history: CubeHistory.fromState(step.setup),
      result: _engine.check(step, step.setup),
    );
  }

  void _attach() {
    final controller = _simulator.animation;
    if (identical(controller, _controller) || isClosed) return;
    _controller?.removeListener(_sync);
    _controller = controller;
    if (controller != null) {
      _configure();
      controller.loadHistory(state.history);
      controller.addListener(_sync);
    }
    _sync();
  }

  void _configure() {
    _simulator.configureControls(
      speed: _demo ? _speed / 3 : _settings.speed,
      direct: !_demo && _settings.directDrag,
      manual: false,
    );
  }

  void _sync() {
    if (isClosed) return;
    final controller = _controller;
    final ready = controller != null && !controller.isFaulted;
    final history = controller?.committedHistory ?? state.history;
    final changed =
        !identical(history, state.history) || _index != state.stepIndex;
    final busy = controller?.isBusy ?? false;
    final paused = controller?.paused ?? false;
    if (!busy) {
      _playing = false;
      _reversing = false;
    }
    if (changed) _checked = false;
    if (!changed &&
        state.demo == _demo &&
        state.playing == _playing &&
        state.speed == _speed &&
        state.paused == paused &&
        state.reversing == _reversing &&
        state.busy == busy &&
        state.ready == ready &&
        state.error == controller?.error &&
        state.showHint == _hint &&
        state.checked == _checked) {
      return;
    }
    final result = changed
        ? _engine.check(_lesson.steps[_index], history.state)
        : state.result;
    if (!_demo && ready && changed && !busy && result.completed) {
      unawaited(_course.completeStep(_lesson, _index));
    }
    emit(
      LearningState(
        lesson: _lesson,
        stepIndex: _index,
        history: history,
        result: result,
        ready: ready,
        busy: busy,
        showHint: _hint,
        checked: _checked,
        error: controller?.error,
        demo: _demo,
        playing: _playing,
        paused: paused,
        reversing: _reversing,
        speed: _speed,
      ),
    );
  }

  void turn(CubeMove move) {
    if (!_demo && state.canAct) {
      _controller?.enqueue(_lesson.frame.convert(move));
    }
  }

  void undo() {
    if (!_demo && state.canAct) _controller?.undo();
  }

  void toggleHint() {
    _hint = !_hint;
    _sync();
  }

  void check() {
    if (!state.canAct) return;
    _checked = true;
    _sync();
  }

  void reset() {
    _hint = false;
    _checked = false;
    _controller?.loadHistory(
      CubeHistory.fromState(_lesson.steps[_index].setup),
    );
  }

  void nextStep() {
    if (!state.complete || state.lastStep) return;
    _index++;
    reset();
  }

  void setDemo(bool demo) {
    final controller = _controller;
    if (controller == null || !state.ready || demo == _demo) return;
    controller.removeListener(_sync);
    final history = demo ? CubeHistory.fromState(state.step.setup) : _practice!;
    _practice = demo ? controller.committedHistory : null;
    controller.loadHistory(history);
    _configure();
    controller.addListener(_sync);
    _sync();
  }

  void setSpeed(double speed) {
    if (!_demo || !speeds.contains(speed)) return;
    _speed = speed;
    _configure();
    _sync();
  }

  void play() {
    if (!state.canStep || state.finished) return;
    _playing = true;
    if (state.paused) {
      _controller!.setPaused(false);
    } else {
      _controller!.enqueueAll(state.step.engineMoves.skip(state.played));
    }
  }

  void pause() {
    if (!state.playing) return;
    _playing = false;
    _controller!.setPaused(true);
  }

  void previousMove() {
    if (!state.canStep || state.played == 0) return;
    if (state.paused) _controller!.cancelActive();
    _reversing = true;
    _controller!.undo();
  }

  void nextMove() {
    if (!state.canStep || state.finished) return;
    final controller = _controller!;
    if (state.paused && controller.isAnimating) {
      controller.clearPending();
      controller.setPaused(false);
    } else {
      if (state.paused) controller.cancelActive();
      controller.enqueue(state.step.engineMoves[state.played]);
    }
  }

  @override
  Future<void> close() {
    _controller?.removeListener(_sync);
    unawaited(_subscription.cancel());
    return super.close();
  }
}
