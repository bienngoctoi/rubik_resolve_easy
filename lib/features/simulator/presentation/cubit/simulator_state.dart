import '../rendering/cube_renderer.dart';
import '../controllers/cube_animation_controller.dart';

enum SimulatorStatus { loading, ready, failure }

final class SimulatorState {
  const SimulatorState.loading()
    : status = SimulatorStatus.loading,
      renderer = null,
      animation = null,
      error = null;

  const SimulatorState.ready(this.renderer, this.animation)
    : status = SimulatorStatus.ready,
      error = null;

  const SimulatorState.failure(this.error)
    : status = SimulatorStatus.failure,
      renderer = null,
      animation = null;

  final SimulatorStatus status;
  final CubeRenderer? renderer;
  final CubeAnimationController? animation;
  final String? error;
}
