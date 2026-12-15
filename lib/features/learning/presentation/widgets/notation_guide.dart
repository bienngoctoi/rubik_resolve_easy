import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../simulator/domain/models/cube_color.dart';
import '../../../simulator/domain/models/cube_face.dart';
import '../../../simulator/domain/models/cube_move.dart';
import '../../domain/learning_lesson.dart';

Future<void> showNotationGuide(
  BuildContext context,
  LessonFrame frame,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.colors.surface,
  constraints: BoxConstraints(
    maxWidth: 560,
    maxHeight: MediaQuery.sizeOf(context).height * .9,
  ),
  builder: (context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(Studio.inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Move notation', style: context.type.titleLarge),
              ),
              const CloseButton(),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: Studio.gap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Studio.gap,
                children: [
                  Text(
                    frame.instruction,
                    style: context.type.titleSmall?.copyWith(
                      color: context.colors.primary,
                    ),
                  ),
                  const Text(
                    'Read from left to right. Imagine looking straight at the face you are turning from outside the cube.',
                  ),
                  for (final (_, icon, label) in _directions)
                    Row(
                      spacing: Studio.gap,
                      children: [
                        Icon(icon, color: context.colors.secondary),
                        Expanded(child: Text(label)),
                      ],
                    ),
                  Card(
                    child: Column(
                      children: [
                        for (final face in CubeFace.values) ...[
                          if (face != CubeFace.up) const Divider(),
                          _FaceRow(face, frame.face(face).solvedColor),
                        ],
                      ],
                    ),
                  ),
                  const Text(
                    'Drag the background to look around. The letters stay with their center colors. In practice, turn a layer with the move buttons or drag an edge or corner when direct drag is on.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

const _directions = [
  (1, Icons.rotate_right_rounded, 'Letter alone · 90° clockwise'),
  (3, Icons.rotate_left_rounded, "Prime (') · 90° counterclockwise"),
  (2, Icons.sync_rounded, 'Double (2) · 180° either way'),
];

class _FaceRow extends StatelessWidget {
  const _FaceRow(this.face, this.center);

  final CubeFace face;
  final CubeColor center;

  @override
  Widget build(BuildContext context) {
    final color = switch (center) {
      CubeColor.white => Colors.white,
      CubeColor.yellow => Colors.yellow,
      CubeColor.red => Colors.red,
      CubeColor.orange => Colors.orange,
      CubeColor.green => Colors.green,
      CubeColor.blue => Colors.blue,
    };
    final name = switch (face) {
      CubeFace.up => 'Upper',
      CubeFace.down => 'Down',
      CubeFace.right => 'Right',
      CubeFace.left => 'Left',
      CubeFace.front => 'Front',
      CubeFace.back => 'Back',
    };
    return Padding(
      padding: const EdgeInsets.all(Studio.gap),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Studio.small,
        runSpacing: Studio.small,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Studio.small,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(color: context.colors.outlineVariant),
                ),
                child: const SizedBox.square(dimension: 16),
              ),
              Flexible(child: Text('$name · ${center.name}')),
            ],
          ),
          Wrap(
            spacing: Studio.gap,
            runSpacing: Studio.small,
            children: [
              for (final (turns, icon, label) in _directions)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: context.colors.secondary),
                    Text(
                      CubeMove(face, turns).notation,
                      style: context.type.titleSmall,
                      semanticsLabel: '$name face, $label',
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
