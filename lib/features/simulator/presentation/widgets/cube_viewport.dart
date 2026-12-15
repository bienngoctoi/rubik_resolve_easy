import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/models/cube_move.dart';
import '../controllers/orbit_camera_controller.dart';
import '../controllers/cube_animation_controller.dart';
import '../controllers/cube_touch_controller.dart';
import '../cubit/simulator_cubit.dart';
import '../rendering/cube_renderer.dart';

/// View commands contain only camera intent. Cubie transforms stay in Scene.
class CubeViewportController extends ChangeNotifier {
  CubeViewportController({
    this.flipX = false,
    this.flipY = false,
    this.moveLabel,
  }) {
    if (flipY) {
      _orientCamera();
      camera.advance(2);
    }
  }

  final bool flipX;
  final bool flipY;
  final String Function(CubeMove)? moveLabel;
  final camera = OrbitCameraController();

  void _orientCamera() {
    if (flipY) {
      camera.orbit(
        -2 * OrbitCameraController.defaultYaw,
        -2 * OrbitCameraController.defaultPitch,
      );
    }
  }

  void resetCamera() {
    camera.reset();
    _orientCamera();
    notifyListeners();
  }

  void zoomIn() => zoomBy(1.16);
  void zoomOut() => zoomBy(1 / 1.16);

  void zoomBy(double factor) {
    camera.zoomBy(factor);
    notifyListeners();
  }

  void orbitBy(double yaw, double pitch) {
    camera.orbit(yaw, pitch);
    notifyListeners();
  }
}

class CubeViewport extends StatefulWidget {
  const CubeViewport({
    super.key,
    required this.controller,
    this.sensitivity = 1,
  });

  final CubeViewportController controller;
  final double sensitivity;

  @override
  State<CubeViewport> createState() => _CubeViewportState();
}

class _CubeViewportState extends State<CubeViewport>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final _repaint = ValueNotifier(0);
  Duration _previousTick = Duration.zero;
  double _warmupSeconds = 0;
  double _lastScale = 1;
  int _lastPointerCount = 0;
  bool _active = true;
  bool _paintFailureScheduled = false;
  CubeRenderer? _currentRenderer;
  CubeAnimationController? _animation;
  CubeTouchController? _touch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    widget.controller.addListener(_onViewCommand);
  }

  @override
  void didUpdateWidget(covariant CubeViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onViewCommand);
      widget.controller.addListener(_onViewCommand);
      _touch?.cancel(clearPointers: true);
      _wake();
    }
  }

  @override
  void didChangeMetrics() {
    _touch?.cancel(clearPointers: true);
    _repaint.value++;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      _warmupSeconds = 0.4;
      _wake();
    } else {
      _touch?.cancel(clearPointers: true);
      _ticker.stop();
    }
  }

  void _onViewCommand() {
    if (_touch?.trackingTurn ?? false) {
      _touch?.cancel();
      _repaint.value++;
    }
    _wake();
  }

  void _wake() {
    if (!_active || _currentRenderer == null || _ticker.isActive) return;
    _previousTick = Duration.zero;
    _ticker.start();
  }

  void _onAnimationChanged() {
    if ((_touch?.trackingTurn ?? false) && !_animation!.isGesturing) {
      _touch!.cancel();
    }
    if (_animation?.isFaulted ?? false) {
      _onPaintError(StateError(_animation!.error!), StackTrace.current);
    }
    _repaint.value++;
    _wake();
  }

  void _tick(Duration elapsed) {
    final delta = _previousTick == Duration.zero
        ? 1 / 60
        : ((elapsed - _previousTick).inMicroseconds / 1000000).clamp(0.0, 0.05);
    _previousTick = elapsed;
    _warmupSeconds -= delta;
    final cameraChanged = widget.controller.camera.advance(delta);
    final cubeChanged = _animation?.advance(delta) ?? false;
    final changed = cameraChanged || cubeChanged;
    if (changed || _warmupSeconds > 0) _repaint.value++;
    if (widget.controller.camera.isSettled &&
        !(_animation?.hasWork ?? false) &&
        _warmupSeconds <= 0) {
      _ticker.stop();
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Size size) {
    if (!_active) return;
    // Reset scale baseline when fingers are added/removed, avoiding a jump
    // between a one-finger orbit and two-finger pinch.
    if (_lastPointerCount != details.pointerCount) {
      _lastPointerCount = details.pointerCount;
      _lastScale = details.scale;
      return;
    }
    if (details.pointerCount >= 2) {
      widget.controller.zoomBy(details.scale / _lastScale);
      _lastScale = details.scale;
    } else if (_touch?.orbiting ?? false) {
      final sensitivity =
          widget.sensitivity * math.pi * 1.3 / math.max(240, size.shortestSide);
      final controller = widget.controller;
      final yawSign = controller.flipX != controller.flipY ? 1.0 : -1.0;
      controller.orbitBy(
        yawSign * details.focalPointDelta.dx * sensitivity,
        details.focalPointDelta.dy * sensitivity,
      );
    }
  }

  void _onPaintError(Object error, StackTrace stackTrace) {
    if (_paintFailureScheduled) return;
    _paintFailureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ticker.stop();
      context.read<SimulatorCubit>().reportRenderFailure(error, stackTrace);
    });
  }

  Widget _orient(Widget child) {
    final controller = widget.controller;
    if (!controller.flipX && !controller.flipY) return child;
    return Transform.flip(
      flipX: controller.flipX,
      flipY: controller.flipY,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SimulatorCubit, SimulatorState>(
      buildWhen: (previous, current) => previous.status != current.status,
      builder: (context, state) {
        final cubit = context.read<SimulatorCubit>();
        if (cubit.animation != _animation) {
          _animation?.removeListener(_onAnimationChanged);
          _animation = cubit.animation;
          _animation?.addListener(_onAnimationChanged);
          _touch = _animation == null ? null : CubeTouchController(_animation!);
        }
        final renderer = cubit.renderer;
        if (renderer != _currentRenderer) {
          _currentRenderer = renderer;
          _paintFailureScheduled = false;
          _ticker.stop();
          if (renderer != null) {
            _warmupSeconds = 1;
            _wake();
          }
        }
        if (state.status == SimulatorStatus.failure) {
          return _ViewportMessage(
            icon: Icons.view_in_ar_rounded,
            title: 'The studio could not open',
            message: state.error ?? 'Please try opening the 3D view again.',
            action: FilledButton.icon(
              onPressed: context.read<SimulatorCubit>().retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          );
        }
        if (renderer == null) {
          return const _ViewportMessage(
            title: 'Preparing your cube',
            message: 'Setting up the 3D view…',
            action: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return Semantics(
              label: 'Interactive 3D Rubik cube',
              hint:
                  'Drag an outer row or column to turn. Drag outside the cube to orbit. Pinch or scroll to zoom.',
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: _orient(
                  Listener(
                    onPointerDown: (event) {
                      if (!_active || size.isEmpty) return;
                      _touch?.down(
                        event.pointer,
                        event.localPosition,
                        size,
                        renderer,
                        widget.controller.camera,
                      );
                      _repaint.value++;
                    },
                    onPointerMove: (event) {
                      _touch?.move(event.pointer, event.localPosition, size);
                    },
                    onPointerUp: (event) {
                      _touch?.up(event.pointer);
                      _repaint.value++;
                    },
                    onPointerCancel: (event) {
                      _touch?.up(event.pointer, cancelled: true);
                      _repaint.value++;
                    },
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        GestureBinding.instance.pointerSignalResolver.register(
                          event,
                          (signal) {
                            final scroll = signal as PointerScrollEvent;
                            widget.controller.zoomBy(
                              math.exp(-scroll.scrollDelta.dy * 0.0015),
                            );
                          },
                        );
                      }
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: (details) {
                        _lastScale = 1;
                        _lastPointerCount = details.pointerCount;
                      },
                      onScaleUpdate: (details) => _onScaleUpdate(details, size),
                      onDoubleTap: widget.controller.resetCamera,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('cube_scene_paint'),
                          painter: _CubePainter(
                            renderer: renderer,
                            camera: widget.controller.camera,
                            pixelRatio: MediaQuery.devicePixelRatioOf(context),
                            repaint: _repaint,
                            outline: () => _touch?.outline,
                            onError: _onPaintError,
                            isSafeToRender: () =>
                                !(_animation?.isFaulted ?? false),
                          ),
                          child: _orient(
                            _TurnFeedback(
                              animation: _animation!,
                              moveLabel: widget.controller.moveLabel,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onViewCommand);
    _animation?.removeListener(_onAnimationChanged);
    _touch?.cancel(clearPointers: true);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }
}

class _TurnFeedback extends StatelessWidget {
  const _TurnFeedback({required this.animation, this.moveLabel});

  final CubeAnimationController animation;
  final String Function(CubeMove)? moveLabel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: animation,
    builder: (context, _) {
      final move = animation.gestureMove;
      if (move == null) return const SizedBox.expand();
      return Align(
        alignment: Alignment.topCenter,
        child: Container(
          key: const ValueKey('turn_feedback'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Studio.lime,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            moveLabel?.call(move) ?? move.notation,
            style: const TextStyle(
              color: Studio.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    },
  );
}

class _CubePainter extends CustomPainter {
  _CubePainter({
    required this.renderer,
    required this.camera,
    required this.pixelRatio,
    required Listenable repaint,
    required this.outline,
    required this.onError,
    required this.isSafeToRender,
  }) : super(repaint: repaint);

  final CubeRenderer renderer;
  final OrbitCameraController camera;
  final double pixelRatio;
  final void Function(Object, StackTrace) onError;
  final bool Function() isSafeToRender;
  final Path? Function() outline;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isSafeToRender()) return;
    try {
      renderer.render(canvas, size, camera, pixelRatio: pixelRatio);
      final selection = outline();
      if (selection != null) {
        final border = Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(
          selection,
          border
            ..strokeWidth = 5
            ..color = const Color(0xAC0B111B),
        );
        canvas.drawPath(
          selection,
          border
            ..strokeWidth = 2.5
            ..color = Studio.lime,
        );
      }
    } catch (error, stackTrace) {
      onError(error, stackTrace);
    }
  }

  @override
  bool shouldRepaint(covariant _CubePainter oldDelegate) =>
      renderer != oldDelegate.renderer ||
      camera != oldDelegate.camera ||
      pixelRatio != oldDelegate.pixelRatio;
}

class _ViewportMessage extends StatelessWidget {
  const _ViewportMessage({
    this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData? icon;
  final String title;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Studio.gap),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 32, color: context.colors.primary),
              const SizedBox(height: 16),
            ],
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            action,
          ],
        ),
      ),
    );
  }
}
