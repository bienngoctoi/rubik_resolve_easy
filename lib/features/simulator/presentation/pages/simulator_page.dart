import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../../app/theme/app_theme.dart';
import '../cubit/simulator_cubit.dart';
import '../widgets/cube_viewport.dart';
import '../widgets/simulator_controls.dart';

class SimulatorPage extends StatefulWidget {
  const SimulatorPage({super.key});

  @override
  State<SimulatorPage> createState() => _SimulatorPageState();
}

class _SimulatorPageState extends State<SimulatorPage> {
  final _viewport = CubeViewportController();

  @override
  void dispose() {
    _viewport.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GetIt.instance<SimulatorCubit>()..initialize(),
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF121D2C), StudioColors.background],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final landscape =
                    constraints.maxWidth >= 560 &&
                    constraints.maxWidth > constraints.maxHeight;
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final compact =
                    constraints.maxHeight < 650 ||
                    constraints.maxWidth < 360 ||
                    (textScale > 1.2 && constraints.maxHeight < 760);
                final inset = constraints.maxWidth >= 1000 ? 40.0 : 20.0;
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    compact ? 12 : 24,
                    inset,
                    compact ? 12 : 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(compact: compact),
                      SizedBox(height: compact ? 12 : 24),
                      Expanded(
                        child: landscape
                            ? _landscape(
                                context,
                                compact ||
                                    constraints.maxHeight < 760 ||
                                    textScale > 1.2,
                              )
                            : _portrait(context, compact),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _portrait(BuildContext context, bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) ...[
          Text('YOUR CUBE. EVERY ANGLE.', style: _eyebrow(context)),
          const SizedBox(height: 10),
          Text(
            'Find your perspective.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
        ],
        Expanded(child: _CubeStage(controller: _viewport)),
        BlocBuilder<SimulatorCubit, SimulatorState>(
          builder: (context, state) {
            final animation = state.animation;
            if (animation == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                height: compact ? 180 : 210,
                child: SingleChildScrollView(
                  key: const ValueKey('simulator_controls_scroll'),
                  child: SimulatorControls(controller: animation),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        _ViewControls(controller: _viewport, vertical: false, compact: compact),
      ],
    );
  }

  Widget _landscape(BuildContext context, bool compact) {
    return Row(
      children: [
        Expanded(child: _CubeStage(controller: _viewport)),
        SizedBox(width: compact ? 20 : 40),
        SizedBox(
          width: compact ? 210 : 270,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!compact) ...[
                      Text('YOUR CUBE. EVERY ANGLE.', style: _eyebrow(context)),
                      const SizedBox(height: 16),
                      Text(
                        'A classic.\nA new perspective.',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Drag a row or column to turn it.\nDrag outside the cube to orbit.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 32),
                    ],
                    _ViewControls(
                      controller: _viewport,
                      vertical: true,
                      compact: compact,
                    ),
                    BlocBuilder<SimulatorCubit, SimulatorState>(
                      builder: (context, state) {
                        final animation = state.animation;
                        if (animation == null) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: SimulatorControls(controller: animation),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

TextStyle? _eyebrow(BuildContext context) => Theme.of(
  context,
).textTheme.labelSmall?.copyWith(color: StudioColors.accent);

class _Header extends StatelessWidget {
  const _Header({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: StudioColors.accent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.view_in_ar_rounded,
            color: StudioColors.background,
            size: 28,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rubik Studio',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!compact) ...[
                const SizedBox(height: 3),
                Text(
                  'PLAY · EXPLORE · DISCOVER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: StudioColors.line),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Text(
            '3 × 3',
            style: TextStyle(
              color: StudioColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }
}

class _CubeStage extends StatelessWidget {
  const _CubeStage({required this.controller});

  final CubeViewportController controller;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, 0.1),
          radius: 0.72,
          colors: [Color(0x1C6DA3C1), Color(0x00101B29)],
        ),
      ),
      child: CubeViewport(controller: controller),
    );
  }
}

class _ViewControls extends StatelessWidget {
  const _ViewControls({
    required this.controller,
    required this.vertical,
    required this.compact,
  });

  final CubeViewportController controller;
  final bool vertical;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final reset = Tooltip(
      message: 'Reset camera',
      child: FilledButton.icon(
        onPressed: controller.resetCamera,
        icon: const Icon(Icons.center_focus_strong_rounded, size: 19),
        label: const Text('Reset view'),
      ),
    );
    final zoom = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Zoom out',
          onPressed: controller.zoomOut,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(width: vertical ? 12 : 8),
        IconButton(
          tooltip: 'Zoom in',
          onPressed: controller.zoomIn,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
    if (!vertical) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: reset),
              const SizedBox(width: 12),
              zoom,
            ],
          ),
          SizedBox(height: compact ? 10 : 18),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 20,
            runSpacing: 8,
            children: [
              _GestureHint(
                icon: Icons.swipe_rounded,
                label: 'Drag to turn or orbit',
              ),
              _GestureHint(icon: Icons.pinch_rounded, label: 'Pinch to zoom'),
            ],
          ),
        ],
      );
    }
    return Container(
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        color: StudioColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudioColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            Text('VIEW CONTROLS', style: _eyebrow(context)),
            const SizedBox(height: 18),
          ],
          reset,
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Zoom',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              zoom,
            ],
          ),
          SizedBox(height: compact ? 12 : 22),
          const _GestureHint(
            icon: Icons.swipe_rounded,
            label: 'Drag to turn or orbit',
          ),
          const SizedBox(height: 10),
          const _GestureHint(
            icon: Icons.pinch_rounded,
            label: 'Pinch or scroll to zoom',
          ),
        ],
      ),
    );
  }
}

class _GestureHint extends StatelessWidget {
  const _GestureHint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: StudioColors.muted),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(color: StudioColors.muted, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
