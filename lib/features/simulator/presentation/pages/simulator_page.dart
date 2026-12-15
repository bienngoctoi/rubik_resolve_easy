import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/studio_widgets.dart';
import '../../../settings/settings_cubit.dart';
import '../controllers/cube_animation_controller.dart';
import '../cubit/simulator_cubit.dart';
import '../widgets/cube_viewport.dart';
import '../widgets/simulator_controls.dart';
import '../widgets/session_bar.dart';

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

  void _configure(BuildContext context, StudioSettings settings) {
    context.read<SimulatorCubit>().configureControls(
      speed: settings.speed,
      direct: settings.directDrag,
      manual: settings.manualControls,
    );
  }

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => GetIt.instance<SimulatorCubit>()..initialize(),
    child: Scaffold(
      appBar: const StudioBar('Simulator', settings: true),
      body: SafeArea(
        child: MultiBlocListener(
          listeners: [
            BlocListener<SimulatorCubit, SimulatorState>(
              listenWhen: (previous, current) =>
                  previous.status != current.status &&
                  current.status == SimulatorStatus.ready,
              listener: (context, state) =>
                  _configure(context, context.read<SettingsCubit>().state),
            ),
            BlocListener<SettingsCubit, StudioSettings>(
              listenWhen: (previous, current) =>
                  previous.speed != current.speed ||
                  previous.directDrag != current.directDrag ||
                  previous.manualControls != current.manualControls,
              listener: _configure,
            ),
          ],
          child: BlocBuilder<SettingsCubit, StudioSettings>(
            buildWhen: (previous, current) =>
                previous.sensitivity != current.sensitivity ||
                previous.manualControls != current.manualControls ||
                previous.directDrag != current.directDrag,
            builder: (context, settings) => LayoutBuilder(
              builder: (context, bounds) {
                final wide =
                    bounds.maxWidth >= 560 &&
                    bounds.maxWidth > bounds.maxHeight;
                final inset = bounds.maxWidth < 360 || bounds.maxHeight < 400
                    ? Studio.small
                    : Studio.inset;
                final stage = _Stage(_viewport, settings.sensitivity);
                final controls = SimulatorControls(
                  manual: settings.manualControls || !settings.directDrag,
                  direct: settings.directDrag,
                );
                if (wide) {
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1440),
                      child: Row(
                        children: [
                          Expanded(child: stage),
                          SizedBox(
                            width: (bounds.maxWidth * .42).clamp(265.0, 420.0),
                            child: SingleChildScrollView(
                              padding: EdgeInsets.all(inset),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SessionBar(),
                                  SizedBox(height: inset),
                                  controls,
                                  SizedBox(height: inset),
                                  _ViewControls(_viewport),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, inset),
                  child: Column(
                    children: [
                      const SessionBar(),
                      Expanded(child: stage),
                      if (bounds.maxHeight > 655 &&
                          MediaQuery.textScalerOf(context).scale(1) < 1.5)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Studio.gap),
                          child:
                              BlocSelector<
                                SimulatorCubit,
                                SimulatorState,
                                CubeInteractionMode
                              >(
                                selector: (state) => state.mode,
                                builder: (context, mode) => Text(
                                  switch (mode) {
                                    CubeInteractionMode.auto =>
                                      'Drag a layer to turn  ·  Drag outside to orbit',
                                    CubeInteractionMode.orbit =>
                                      'Drag to orbit  ·  Pinch to zoom',
                                    CubeInteractionMode.turn =>
                                      'Drag left or right to turn the selected face',
                                  },
                                  textAlign: TextAlign.center,
                                  style: context.type.bodySmall,
                                ),
                              ),
                        ),
                      _ViewControls(_viewport),
                      const SizedBox(height: Studio.small),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: bounds.maxHeight * .43,
                          maxWidth: 560,
                        ),
                        child: SingleChildScrollView(
                          key: const ValueKey('simulator_controls_scroll'),
                          child: controls,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _Stage extends StatelessWidget {
  const _Stage(this.controller, this.sensitivity);
  final CubeViewportController controller;
  final double sensitivity;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        colors: [
          context.colors.secondary.withValues(alpha: .21),
          context.colors.secondary.withValues(alpha: 0),
        ],
        radius: .65,
      ),
    ),
    child: CubeViewport(controller: controller, sensitivity: sensitivity),
  );
}

class _ViewControls extends StatelessWidget {
  const _ViewControls(this.controller);
  final CubeViewportController controller;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: Studio.small,
    runSpacing: 4,
    children: [
      IconButton(
        tooltip: 'Zoom out',
        onPressed: controller.zoomOut,
        icon: const Icon(Icons.remove_rounded),
      ),
      if (MediaQuery.textScalerOf(context).scale(15) > 18)
        IconButton(
          tooltip: 'Reset camera',
          onPressed: controller.resetCamera,
          icon: const Icon(Icons.center_focus_strong_rounded),
        )
      else
        Tooltip(
          message: 'Reset camera',
          child: OutlinedButton.icon(
            onPressed: controller.resetCamera,
            icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
            label: const Text('Reset view'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
      IconButton(
        tooltip: 'Zoom in',
        onPressed: controller.zoomIn,
        icon: const Icon(Icons.add_rounded),
      ),
    ],
  );
}
