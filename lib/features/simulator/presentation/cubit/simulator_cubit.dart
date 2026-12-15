import 'package:flutter_bloc/flutter_bloc.dart';

import '../rendering/cube_renderer.dart';
import '../controllers/cube_animation_controller.dart';
import 'simulator_state.dart';

export 'simulator_state.dart';

class SimulatorCubit extends Cubit<SimulatorState> {
  SimulatorCubit(this._createRenderer) : super(const SimulatorState.loading());

  final Future<CubeRenderer> Function() _createRenderer;
  CubeRenderer? _renderer;
  CubeAnimationController? _animation;
  bool _initializing = false;
  int _request = 0;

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
      _animation = CubeAnimationController(target: renderer);
      emit(SimulatorState.ready(renderer, _animation));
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
    _animation?.dispose();
    _animation = null;
    _renderer?.dispose();
    _renderer = null;
  }
}
