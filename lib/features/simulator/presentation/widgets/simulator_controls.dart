import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../controllers/cube_animation_controller.dart';
import '../cubit/simulator_cubit.dart';

class SimulatorControls extends StatefulWidget {
  const SimulatorControls({super.key, this.manual = true, this.direct = true});
  final bool manual;
  final bool direct;

  @override
  State<SimulatorControls> createState() => _SimulatorControlsState();
}

class _SimulatorControlsState extends State<SimulatorControls> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SimulatorCubit>();
    return BlocBuilder<SimulatorCubit, SimulatorState>(
      buildWhen: (previous, next) =>
          previous.status != next.status ||
          previous.isBusy != next.isBusy ||
          previous.mode != next.mode ||
          previous.isScrambling != next.isScrambling ||
          previous.scrambleNotation != next.scrambleNotation ||
          previous.pendingCount != next.pendingCount ||
          !identical(previous.cubeState, next.cubeState) ||
          previous.error != next.error,
      builder: (context, state) {
        final controller = cubit.animation;
        if (controller == null) return const SizedBox.shrink();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(Studio.gap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _History(state),
                const SizedBox(height: Studio.gap),
                LayoutBuilder(
                  builder: (context, bounds) {
                    final scramble = FilledButton.icon(
                      key: const ValueKey('action_scramble'),
                      onPressed: state.isBusy ? null : cubit.scramble,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.shuffle_rounded, size: 20),
                      label: const Text('Scramble'),
                    );
                    final tools = [
                      IconButton(
                        key: const ValueKey('action_undo'),
                        tooltip: 'Undo',
                        onPressed: state.canUndo ? cubit.undo : null,
                        icon: const Icon(Icons.undo_rounded),
                      ),
                      IconButton(
                        key: const ValueKey('action_redo'),
                        tooltip: 'Redo',
                        onPressed: state.canRedo ? cubit.redo : null,
                        icon: const Icon(Icons.redo_rounded),
                      ),
                      IconButton(
                        key: const ValueKey('action_reset_cube'),
                        tooltip: 'Reset cube',
                        onPressed: cubit.reset,
                        icon: const Icon(Icons.restart_alt_rounded),
                      ),
                    ];
                    if (bounds.maxWidth <
                        170 + MediaQuery.textScalerOf(context).scale(15) * 9) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 8,
                        children: [
                          scramble,
                          Wrap(
                            alignment: WrapAlignment.spaceEvenly,
                            children: tools,
                          ),
                        ],
                      );
                    }
                    return Row(
                      spacing: 6,
                      children: [
                        Expanded(child: scramble),
                        ...tools,
                      ],
                    );
                  },
                ),
                if (state.error != null)
                  Text(
                    state.error!,
                    style: TextStyle(color: context.colors.error),
                  ),
                if (widget.manual) ...[
                  const SizedBox(height: Studio.small),
                  const Divider(),
                  TextButton(
                    key: const ValueKey('manual_toggle'),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.onSurface,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.tune_rounded),
                        const SizedBox(width: 10),
                        const Expanded(child: Text('Manual moves')),
                        Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                        ),
                      ],
                    ),
                  ),
                  if (_expanded)
                    _ManualPanel(controller, direct: widget.direct),
                ],
                if (state.pendingCount > 0 || state.isScrambling)
                  TextButton.icon(
                    key: const ValueKey('action_clear_queue'),
                    icon: const Icon(Icons.clear_all_rounded),
                    onPressed: state.pendingCount > 0
                        ? controller.clearPending
                        : null,
                    label: Text('Clear queue (${state.pendingCount})'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.state);
  final SimulatorState state;

  @override
  Widget build(BuildContext context) {
    final count = state.scrambleNotation.isEmpty
        ? state.history.length
        : state.moveCount;
    final recent = count.clamp(0, 40);
    return Column(
      children: [
        if (state.scrambleNotation.isNotEmpty)
          _Sequence(
            key: ValueKey(state.scrambleNotation),
            label: 'Scramble',
            notation: state.scrambleNotation,
          ),
        _Sequence(
          label: 'History',
          showEnd: true,
          notation: recent == 0
              ? 'No moves yet'
              : state.history
                    .skip(state.history.length - recent)
                    .map((move) => move.notation)
                    .join('  '),
        ),
      ],
    );
  }
}

class _Sequence extends StatelessWidget {
  const _Sequence({
    super.key,
    required this.label,
    required this.notation,
    this.showEnd = false,
  });
  final String label;
  final String notation;
  final bool showEnd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
    child: Row(
      children: [
        Expanded(child: Text(label, style: context.type.bodySmall)),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: SingleChildScrollView(
            reverse: showEnd,
            scrollDirection: Axis.horizontal,
            child: Text(
              notation,
              key: ValueKey('notation_$label'),
              style: context.type.titleSmall?.copyWith(
                fontFeatures: Studio.numbers,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ManualPanel extends StatefulWidget {
  const _ManualPanel(this.controller, {required this.direct});
  final CubeAnimationController controller;
  final bool direct;

  @override
  State<_ManualPanel> createState() => _ManualPanelState();
}

class _ManualPanelState extends State<_ManualPanel> {
  bool _showAllMoves = false;
  static const _faces = [
    CubeFace.up,
    CubeFace.down,
    CubeFace.left,
    CubeFace.right,
    CubeFace.front,
    CubeFace.back,
  ];

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.direct)
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            children: [
              for (final mode in CubeInteractionMode.values)
                TextButton(
                  key: ValueKey('mode_${mode.name}'),
                  onPressed: controller.isBusy
                      ? null
                      : () => controller.setMode(mode),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: controller.mode == mode
                        ? colors.primary.withValues(alpha: .15)
                        : null,
                    foregroundColor: controller.mode == mode
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                  child: Text(switch (mode) {
                    CubeInteractionMode.auto => 'Auto',
                    CubeInteractionMode.orbit => 'Orbit',
                    CubeInteractionMode.turn => 'Turn',
                  }),
                ),
            ],
          ),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            for (final face in _faces)
              TextButton(
                key: ValueKey('select_face_${face.letter}'),
                onPressed: controller.isBusy
                    ? null
                    : () => setState(() => controller.selectFace(face)),
                style: TextButton.styleFrom(
                  minimumSize: const Size.square(48),
                  padding: EdgeInsets.zero,
                  backgroundColor: controller.selectedFace == face
                      ? colors.secondary.withValues(alpha: .16)
                      : null,
                  foregroundColor: controller.selectedFace == face
                      ? colors.secondary
                      : colors.onSurface,
                ),
                child: Text(face.letter),
              ),
          ],
        ),
        _moves(controller.selectedFace, 'selected_move_'),
        const SizedBox(height: Studio.small),
        Text(switch (controller.mode) {
          CubeInteractionMode.auto =>
            'Drag a layer to turn it. Drag outside to orbit.',
          CubeInteractionMode.orbit => 'Drag anywhere to orbit. Pinch to zoom.',
          CubeInteractionMode.turn =>
            'Drag right for clockwise, left for inverse. Release to turn.',
        }, style: context.type.bodySmall),
        TextButton.icon(
          key: const ValueKey('all_moves_toggle'),
          onPressed: () => setState(() => _showAllMoves = !_showAllMoves),
          icon: Icon(_showAllMoves ? Icons.expand_less : Icons.expand_more),
          label: Text(_showAllMoves ? 'Hide all moves' : 'All 18 moves'),
        ),
        if (_showAllMoves)
          for (final face in _faces) _moves(face, 'move_'),
      ],
    );
  }

  Widget _moves(CubeFace face, String prefix) {
    final controller = widget.controller;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        spacing: 4,
        children: [
          for (final move in [
            CubeMove(face),
            CubeMove(face, 3),
            CubeMove(face, 2),
          ])
            Expanded(
              child: Tooltip(
                message: 'Rotate ${move.notation}',
                child: OutlinedButton(
                  key: ValueKey('$prefix${move.notation}'),
                  style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: controller.isGesturing || controller.isScrambling
                      ? null
                      : () => controller.enqueue(move),
                  child: Text(move.notation),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
