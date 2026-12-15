import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../controllers/orbit_camera_controller.dart';
import '../controllers/cube_animation_controller.dart';
import '../cubit/simulator_cubit.dart';
import '../rendering/cube_renderer.dart';

/// View commands contain only camera intent. Cubie transforms stay in Scene.
class CubeViewportController extends ChangeNotifier {
  final camera = OrbitCameraController();

  void resetCamera() {
    camera.reset();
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
  const CubeViewport({super.key, required this.controller});

  final CubeViewportController controller;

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
  double _turnDrag = 0;
  bool _turnGesture = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    widget.controller.addListener(_wake);
  }

  @override
  void didUpdateWidget(covariant CubeViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_wake);
      widget.controller.addListener(_wake);
      _wake();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      _warmupSeconds = 0.4;
      _wake();
    } else {
      if (_turnGesture) {
        _animation?.finishGesture(cancel: true);
        _turnGesture = false;
      }
      _ticker.stop();
    }
  }

  void _wake() {
    if (!_active || _currentRenderer == null || _ticker.isActive) return;
    _previousTick = Duration.zero;
    _ticker.start();
  }

  void _onAnimationChanged() {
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
    if (_animation?.turnMode ?? false) {
      if (!_turnGesture) return;
      if (details.pointerCount != 1) {
        _animation!.finishGesture(cancel: true);
        _turnGesture = false;
        return;
      }
      _turnDrag += details.focalPointDelta.dx;
      _animation!.previewGesture(_turnDrag / math.max(90, size.width * 0.35));
      return;
    }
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
    } else {
      final sensitivity = math.pi * 1.3 / math.max(240, size.shortestSide);
      widget.controller.orbitBy(
        -details.focalPointDelta.dx * sensitivity,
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

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SimulatorCubit, SimulatorState>(
      builder: (context, state) {
        if (state.animation != _animation) {
          _animation?.removeListener(_onAnimationChanged);
          _animation = state.animation;
          _animation?.addListener(_onAnimationChanged);
          _turnGesture = false;
        }
        final renderer = state.renderer;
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
            message: 'A little polish. A little perspective.',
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
              hint: (_animation?.turnMode ?? false)
                  ? 'Drag right to turn the selected face clockwise, left for inverse.'
                  : 'Drag to orbit. Pinch or scroll to zoom.',
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Listener(
                  onPointerCancel: (_) {
                    if (_turnGesture) {
                      _animation?.finishGesture(cancel: true);
                      _turnGesture = false;
                    }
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
                      if (_animation?.turnMode ?? false) {
                        _turnDrag = 0;
                        _turnGesture =
                            details.pointerCount == 1 &&
                            _animation!.beginGesture();
                        return;
                      }
                      _lastScale = 1;
                      _lastPointerCount = details.pointerCount;
                    },
                    onScaleUpdate: (details) => _onScaleUpdate(details, size),
                    onScaleEnd: (_) {
                      if (_turnGesture) _animation?.finishGesture();
                      _turnGesture = false;
                    },
                    onDoubleTap: widget.controller.resetCamera,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey('cube_scene_paint'),
                        painter: _CubePainter(
                          renderer: renderer,
                          camera: widget.controller.camera,
                          pixelRatio: MediaQuery.devicePixelRatioOf(context),
                          repaint: _repaint,
                          onError: _onPaintError,
                          isSafeToRender: () =>
                              !(_animation?.isFaulted ?? false),
                        ),
                        child: const SizedBox.expand(),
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
    widget.controller.removeListener(_wake);
    _animation?.removeListener(_onAnimationChanged);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }
}

class _CubePainter extends CustomPainter {
  _CubePainter({
    required this.renderer,
    required this.camera,
    required this.pixelRatio,
    required Listenable repaint,
    required this.onError,
    required this.isSafeToRender,
  }) : super(repaint: repaint);

  final CubeRenderer renderer;
  final OrbitCameraController camera;
  final double pixelRatio;
  final void Function(Object, StackTrace) onError;
  final bool Function() isSafeToRender;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isSafeToRender()) return;
    try {
      renderer.render(canvas, size, camera, pixelRatio: pixelRatio);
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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 32, color: const Color(0xFF8AF1CC)),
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
