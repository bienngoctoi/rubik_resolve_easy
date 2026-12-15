import '../../simulator/domain/models/cube_state.dart';
import '../domain/learning_lesson.dart';
import '../domain/lesson_evaluator.dart';

typedef _Exercise = ({
  String title,
  String instruction,
  String hint,
  List<(String, String)> parts,
});

final List<LearningLesson> beginnerCourse = _buildCourse();

List<LearningLesson> _buildCourse() {
  var target = CubeState.solved();
  final lessons = <LearningLesson>[];
  for (final lesson in _syllabus.reversed) {
    final index = lesson.goal.index;
    final frame = index < 2 ? LessonFrame.whiteUp : LessonFrame.yellowUp;
    final steps = [
      for (final exercise in lesson.exercises)
        LearningStep(
          title: exercise.title,
          instruction: exercise.instruction,
          hint: exercise.hint,
          parts: exercise.parts,
          frame: frame,
          checkpoint: lesson.goal,
          target: target,
        ),
    ];
    lessons.add(
      LearningLesson(
        id: lesson.id,
        title: lesson.title,
        description: lesson.description,
        minutes: lesson.minutes,
        prerequisite: index == 0 ? null : _syllabus[index - 1].id,
        frame: frame,
        goal: lesson.goal,
        steps: steps,
      ),
    );
    target = steps.first.setup;
  }
  return List.unmodifiable(lessons.reversed);
}

const _line = [
  ('F', 'Open the front of the middle layer.'),
  ("R U R' U'", 'Flip the two remaining yellow edges.'),
  ("F'", 'Restore the front and check the cross.'),
];
const _elbow = [
  ('F', 'Bring the two side-facing yellow stickers into play.'),
  ("U R U' R'", 'Turn the pair toward the top.'),
  ("F'", 'Return the front column to its starting place.'),
];

const _syllabus = [
  (
    id: 'white-cross',
    title: 'White Cross',
    minutes: 4,
    description:
        'Find the two-color white edges. Match each side color with its center and lift the edge to white.',
    goal: LessonGoal.whiteCross,
    exercises: <_Exercise>[
      (
        title: 'Lift one edge',
        instruction:
            'The white center stays put. Find the white–green edge below green. Turn the front halfway to complete the cross.',
        hint:
            'Orbit underneath to see white. F2 is two F turns. Look for a green stripe above the green center.',
        parts: [
          (
            'F2',
            'Lift the aligned white–green edge without disturbing the other three.',
          ),
        ],
      ),
      (
        title: 'Match the side first',
        instruction:
            'The edge under green has a red side. Move it under the red center before lifting it.',
        hint:
            'D moves this edge to the right. Stop when red meets red, then turn that side twice.',
        parts: [
          ('D', 'Align the white–red edge with its red center.'),
          ('R2', 'Lift the aligned edge to the white center.'),
        ],
      ),
      (
        title: 'Build all four arms',
        instruction:
            'All four white edges are around yellow. Check each side against its center, then lift one edge per side.',
        hint:
            'The four sides already match here. On a different cube, turn D before each lift to line up the next edge.',
        parts: [
          ('F2', 'Lift green.'),
          ('R2', 'Lift red.'),
          ('B2', 'Lift blue.'),
          ('L2', 'Lift orange to complete the cross.'),
        ],
      ),
    ],
  ),
  (
    id: 'white-corners',
    title: 'White Corners',
    minutes: 5,
    description:
        'Read all three colors on each corner and fit it between its matching centers to finish the white layer.',
    goal: LessonGoal.firstLayer,
    exercises: <_Exercise>[
      (
        title: 'Insert on the right',
        instruction:
            'Find white, green and red together at the bottom front right. The white sticker points right. Insert it above its current spot.',
        hint:
            'Line up the corner below its two side centers with D first. Here it is ready. Open the right side with R′.',
        parts: [
          ("R'", 'Bring the destination down.'),
          ("D'", 'Slide the corner into the opening.'),
          ('R', 'Bring the white corner and cross edge back up.'),
        ],
      ),
      (
        title: 'Mirror on the left',
        instruction:
            'Find the white–green–orange corner below its slot. White points left. Mirror the right-hand insertion.',
        hint:
            'Open with L. After the last turn, check the top row of every side as well as the white face.',
        parts: [
          ('L', 'Lower the left slot.'),
          ('D', 'Move the corner into that slot.'),
          ("L'", 'Restore the left column and the white layer.'),
        ],
      ),
    ],
  ),
  (
    id: 'middle',
    title: 'Middle Layer',
    minutes: 7,
    description:
        'Roll the cube so yellow is on top. Insert the four edges without yellow or white into the middle row.',
    goal: LessonGoal.firstTwoLayers,
    exercises: <_Exercise>[
      (
        title: 'Send an edge left',
        instruction:
            'Look above green for the green–red edge. Its top sticker matches the left center. Move it away from that slot first.',
        hint:
            'Align the front sticker with F using U. With yellow up, red is on the left. The final three turns put the white corner back.',
        parts: [
          ("U'", 'Move the edge away from the left slot.'),
          ("L' U L", 'Lift the white corner and pair it with the edge.'),
          ("U F U' F'", 'Insert the pair and restore white.'),
        ],
      ),
      (
        title: 'Send an edge right',
        instruction:
            'The green–orange edge belongs on the right. Mirror the insertion. Repeat this idea for each unsolved middle slot.',
        hint:
            'If every top edge has yellow, insert a top edge to push a misplaced middle edge out first.',
        parts: [
          ('U', 'Move the edge away from the right slot.'),
          ("R U' R'", 'Pair the white corner with its edge.'),
          ("U' F' U F", 'Slide both pieces into their correct slots.'),
        ],
      ),
    ],
  ),
  (
    id: 'yellow-cross',
    title: 'Yellow Cross',
    minutes: 6,
    description:
        'Look only at the four top edges. Turn a line, an L or a dot into a yellow cross.',
    goal: LessonGoal.yellowCross,
    exercises: <_Exercise>[
      (
        title: 'Horizontal line',
        instruction:
            'Two opposite edges show yellow. Hold the line left to right. Open the front, use the right-hand sequence and close it.',
        hint:
            'Ignore yellow corners for now. If the line runs front to back, turn U once before starting.',
        parts: _line,
      ),
      (
        title: 'Back-left L',
        instruction:
            'Yellow appears on the back and left edges. Hold this L in the far left corner and use the U-first variation inside F and F′.',
        hint:
            'Check the two arms touch the blue and red sides. Keep green in front.',
        parts: _elbow,
      ),
      (
        title: 'Start from a dot',
        instruction:
            'No edge shows yellow on top. Use the L sequence to make a line. Turn U to set the line horizontally, then solve the line.',
        hint:
            'Pause after the first F′. The two new yellow edges should point toward green and blue.',
        parts: [
          ..._elbow,
          ('U', 'Rotate the vertical line to horizontal.'),
          ..._line,
        ],
      ),
    ],
  ),
  (
    id: 'yellow-face',
    title: 'Yellow Face',
    minutes: 6,
    description:
        'Keep the cross and twist three corners at a time until the whole top is yellow.',
    goal: LessonGoal.yellowFace,
    exercises: <_Exercise>[
      (
        title: 'Sune',
        instruction:
            'One corner shows yellow on top at front left. The front-right corner shows yellow toward you. Follow the right face through two lifts.',
        hint:
            'The last top turn is a half turn. Let the white layer come apart briefly and finish the sequence.',
        parts: [
          ("R U R' U", 'Move the unsolved corners through the right slot.'),
          ("R U2 R'", 'Twist the remaining corners and restore the slot.'),
        ],
      ),
      (
        title: 'Anti-Sune',
        instruction:
            'Here the single yellow corner points up at back right. Reverse the Sune sequence to twist the corners the other way.',
        hint:
            'Start with the half turn between R and R′. Check all nine top stickers at the end.',
        parts: [
          ("R U2 R'", 'Set up the three corners for the opposite twist.'),
          ("U' R U' R'", 'Complete the twist and recover the lower layers.'),
        ],
      ),
    ],
  ),
  (
    id: 'yellow-corners',
    title: 'Position Yellow Corners',
    minutes: 8,
    description:
        'Compare both side stickers of each top corner with their centers. Exchange the misplaced corners while keeping yellow on top.',
    goal: LessonGoal.yellowCorners,
    exercises: <_Exercise>[
      (
        title: 'Adjacent swap · T',
        instruction:
            'The two left corners already match. Swap the front-right and back-right corners. Some edges will also move.',
        hint:
            'Check the matching pair on the left. After R2, keep going until the final F′ restores the front.',
        parts: [
          ("R U R' U'", 'Open the right pair for the swap.'),
          ("R' F R2 U' R'", 'Move the corner pair through the front slot.'),
          (
            "U' R U R' F'",
            'Restore the layers with the right corners exchanged.',
          ),
        ],
      ),
      (
        title: 'Diagonal swap · Y',
        instruction:
            'The front-right and back-left corners are opposite each other. Swap that diagonal pair while preserving the yellow face.',
        hint:
            'Follow the green–orange corner to front right. The top edges may still need work.',
        parts: [
          ("F R U' R' U'", 'Bring the diagonal pair into the working area.'),
          ("R U R' F'", 'Reposition the first corner and close the front.'),
          ("R U R' U'", 'Set the second corner up for insertion.'),
          ("R' F R F'", 'Restore both layers and the corner orientations.'),
        ],
      ),
    ],
  ),
  (
    id: 'yellow-edges',
    title: 'Position Yellow Edges',
    minutes: 6,
    description:
        'Keep the solved edge at the back and cycle the other three edges to match every center.',
    goal: LessonGoal.solved,
    exercises: <_Exercise>[
      (
        title: 'Cycle three edges · Ua',
        instruction:
            'Blue is solved at the back. Watch where the front edge needs to go. Cycle three edges while keeping the corners in place.',
        hint:
            'Only R and U move. Finish with a half turn on the right and check all six faces.',
        parts: [
          ("R U' R", 'Set aside the front edge.'),
          ('U R U R', 'Cycle the three misplaced edges.'),
          ("U' R' U' R2", 'Return the corners and finish the right side.'),
        ],
      ),
      (
        title: 'Reverse the cycle · Ub',
        instruction:
            'Blue still matches at the back. This time the side colors cycle the other way. Reverse the previous algorithm to finish.',
        hint:
            'Start with R2. If no edge matches on another cube, run one cycle first to make a matching edge.',
        parts: [
          ('R2 U R U', 'Prepare the reverse edge cycle.'),
          ("R' U' R' U'", 'Move the three edges toward their own centers.'),
          ("R' U R'", 'Close the last slot and inspect every side.'),
        ],
      ),
    ],
  ),
];
