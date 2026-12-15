import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/models/cube_face.dart';
import '../../domain/models/cube_move.dart';
import '../controllers/cube_animation_controller.dart';

/// A small testing panel. It only sends intent to the animation owner; the
/// controller decides when moves, history and logical state can be committed.
class SimulatorControls extends StatefulWidget {
  const SimulatorControls({super.key, required this.controller});

  final CubeAnimationController controller;

  @override
  State<SimulatorControls> createState() => _SimulatorControlsState();
}

class _SimulatorControlsState extends State<SimulatorControls> {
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
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: StudioColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: StudioColors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'LAYER CONTROLS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: StudioColors.accent,
                        fontSize: 10,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Text(
                    '${controller.history.length} moves',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final mode in CubeInteractionMode.values) ...[
                    if (mode != CubeInteractionMode.auto)
                      const SizedBox(width: 4),
                    Expanded(
                      child: _ModeButton(
                        label: switch (mode) {
                          CubeInteractionMode.auto => 'Auto',
                          CubeInteractionMode.orbit => 'Orbit',
                          CubeInteractionMode.turn => 'Turn',
                        },
                        selected: controller.mode == mode,
                        onPressed: controller.isBusy
                            ? null
                            : () => controller.setMode(mode),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final face in _faces)
                    ChoiceChip(
                      key: ValueKey('select_face_${face.letter}'),
                      label: Text(face.letter),
                      showCheckmark: false,
                      selected: controller.selectedFace == face,
                      onSelected: controller.isBusy
                          ? null
                          : (_) => controller.selectFace(face),
                      padding: EdgeInsets.zero,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                    ),
                ],
              ),
              Row(
                children: [
                  for (final turns in [1, 3, 2])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _MoveButton(
                          move: CubeMove(controller.selectedFace, turns),
                          controller: controller,
                          keyPrefix: 'selected_move_',
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                switch (controller.mode) {
                  CubeInteractionMode.auto =>
                    'Drag a layer to turn it. Drag outside to orbit.',
                  CubeInteractionMode.orbit =>
                    'Drag anywhere to orbit. Pinch to zoom.',
                  CubeInteractionMode.turn =>
                    'Drag right for clockwise, left for inverse. Release to turn.',
                },
                style: const TextStyle(
                  color: StudioColors.muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _ActionButton(
                    label: 'Reset cube',
                    onPressed: controller.reset,
                  ),
                  _ActionButton(
                    label: 'Scramble',
                    onPressed: controller.isBusy ? null : controller.scramble,
                  ),
                  _ActionButton(
                    label: 'Undo',
                    onPressed: controller.canUndo ? controller.undo : null,
                  ),
                  _ActionButton(
                    label: 'Redo',
                    onPressed: controller.canRedo ? controller.redo : null,
                  ),
                  _ActionButton(
                    label: 'Clear queue',
                    onPressed: controller.pendingCount > 0
                        ? controller.clearPending
                        : null,
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('all_moves_toggle'),
                  onPressed: () => setState(() {
                    _showAllMoves = !_showAllMoves;
                  }),
                  icon: Icon(
                    _showAllMoves ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(
                    _showAllMoves ? 'Hide all moves' : 'All 18 moves',
                  ),
                ),
              ),
              if (_showAllMoves)
                for (final face in _faces)
                  Row(
                    children: [
                      for (final turns in [1, 3, 2])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: _MoveButton(
                              move: CubeMove(face, turns),
                              controller: controller,
                              keyPrefix: 'move_',
                            ),
                          ),
                        ),
                    ],
                  ),
              Text(
                controller.isAnimating
                    ? 'Turning · ${controller.pendingCount} queued'
                    : controller.isGesturing
                    ? 'Release to finish, or drag back to cancel'
                    : 'Ready · ${controller.pendingCount} queued',
                style: const TextStyle(fontSize: 11, color: StudioColors.muted),
              ),
              if (controller.error != null) ...[
                const SizedBox(height: 8),
                Text(
                  controller.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (controller.scrambleNotation.isNotEmpty) ...[
                const SizedBox(height: 8),
                _SequenceText(
                  label: 'Scramble',
                  notation: controller.scrambleNotation,
                ),
              ],
              if (controller.history.isNotEmpty) ...[
                const SizedBox(height: 8),
                _SequenceText(
                  label: 'History',
                  notation: controller.historyNotation,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    key: ValueKey('mode_${label.toLowerCase()}'),
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      backgroundColor: selected
          ? StudioColors.accent.withValues(alpha: 0.15)
          : StudioColors.background,
      foregroundColor: selected ? StudioColors.accent : StudioColors.muted,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    ),
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
  );
}

class _MoveButton extends StatelessWidget {
  const _MoveButton({
    required this.move,
    required this.controller,
    required this.keyPrefix,
  });

  final CubeMove move;
  final CubeAnimationController controller;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Rotate ${move.notation}',
    child: OutlinedButton(
      key: ValueKey('$keyPrefix${move.notation}'),
      onPressed: controller.isGesturing ? null : () => controller.enqueue(move),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        foregroundColor: StudioColors.text,
        side: const BorderSide(color: StudioColors.line),
      ),
      child: Text(move.notation),
    ),
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    key: ValueKey('action_${label.toLowerCase().replaceAll(' ', '_')}'),
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      foregroundColor: StudioColors.accent,
    ),
    child: Text(label),
  );
}

class _SequenceText extends StatelessWidget {
  const _SequenceText({required this.label, required this.notation});

  final String label;
  final String notation;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: StudioColors.muted),
      ),
      const SizedBox(height: 3),
      SelectableText(
        notation,
        style: const TextStyle(fontSize: 12, height: 1.45),
      ),
    ],
  );
}
