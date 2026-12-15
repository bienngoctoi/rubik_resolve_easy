# Phase 3 cube engine

## Phase 2 audit

The baseline passed 85 regular tests and 9 GPU tests. The simulator already had a
pure Dart model, a working 18-move engine, a strict token parser, seeded random
turns and an animation queue. The orbit camera was independent. The Scene renderer
used one node per ID with local sticker meshes. The Android Canvas renderer drew
world stickers. Both accepted the same committed state and transient turn preview.

- The six clockwise directions agreed with the independent cubie fixtures.
  Position and orientation used the same integer rotation, rebuilt for each piece.
  Phase 3 computes it once per move. Face labels and layer membership now have a
  single definition on `CubeFace`.
- Constructors checked ranges, proper rotations, outward stickers, unique IDs and
  slots. They allowed physically unreachable poses and inconsistent definitions.
  `isSolved` could miss an absent sticker. It now checks all 54 expected sites.
- Undo and redo relied on mutable stacks in the Flutter controller. The renderer
  already confirmed each endpoint before commit. A failed undo or redo could leave
  a stale error after a retry. History is now pure Dart and retries clear the error.
- Sequence inversion, a shared formatter, precise parser offsets, physical validation,
  validated scramble results, snapshots and a solver boundary were missing.

## Representation and turns

`CubeLayout.solved()` defines all 26 nonzero integer triples in `[-1, 1]³`.
One, two and three nonzero coordinates identify the six centers, twelve edges
and eight corners respectively. Each immutable `CubieDefinition` holds a stable
`cubie_x_y_z` home ID and a map of local sticker normals to colors. A `CubieState`
adds the current slot and a row-major 3×3 signed permutation matrix with determinant
+1. Its columns are the local axes expressed in world coordinates. Multiplication
by this matrix gives the current world sticker normals.

The frame is right-handed. A move selects the nine positions whose dot product
with its outward normal is 1. Clockwise means −90° about that normal as viewed
from outside the face. A prime reverses the angle and a double squares the
quarter-turn matrix. For rotation `Q` the new position is `Q p` and the new
basis is `Q O`. [The six coordinate formulas](phase_2_coordinates.md) also show
how the renderer interpolates. Floating-point angles are confined to display.

`CubeState` equality compares every piece by ID, including exact center rotation,
independently of list order. `isSolved` checks visible colors. A center rotated
180° can therefore give a different exact state with the same solved appearance.

## API and history

```dart
const parser = CubeMoveParser();
const engine = CubeEngine();
const codec = CubeStateCodec();
final moves = parser.parse("R U R' U'");
final history = CubeHistory().applySequence(moves);
final restored = codec.decode(codec.encode(history.state));
final validated = const CubeValidator().requireValid(restored);
final facelets = validated.toFacelets();
final original = engine.applySequence(restored, engine.inverseSequence(moves));
```

`parse` accepts whitespace-separated uppercase face letters with one optional
ASCII prime or `2`. Empty input yields no moves. `format` uses one space between
moves. Invalid tokens raise `FormatException` with the source and offset. Grouping,
wide moves, slices and whole-cube rotations are outside the grammar.

`CubeScrambler().scramble(length: 20, random: Random(42))` returns immutable
`moves`, `notation` and the validated `state` obtained from solved. `generate`
remains available for move lists. The generator excludes repeated faces and
three consecutive moves on one axis, where the first and last turns could be
combined. This is a practice scramble with no guarantee of uniform state sampling.

`CubeHistory` stores an immutable current state and two stacks of moves shared
between snapshots. Undo applies the inverse and redo applies the original. A new
move drops the redo branch. Reset returns a fresh solved history. Scramble moves
are individually undoable. The simulator queues the generated sequence on the
current cube. Its scramble label shows the plan. History shows the turns actually
committed, including after queue cancellation.

During animation the controller holds a proposed history separately. Only after
`synchronize` and `matches` succeed does it replace the committed history.
Cancellation or failure discards the proposal. If restoration fails, the controller
blocks further turns until recovery. The domain imports only Dart libraries and
local domain files.

## Physical validation

`CubeValidator.validateCubies` accepts pieces before assembling a `CubeState`, so
missing pieces and duplicates can be reported. `validate` checks an assembled cube.
Both return an immutable set of `CubeValidationError` codes. `requireValid` issues
a `ValidatedCube` on success and throws `ArgumentError` on failure.

1. Check 26 unique IDs and slots, 6/12/8 piece counts, fixed centers, nine of each
   color, the exact home definition and sticker count per slot. Match color sets
   to legal pieces to detect duplicates and omissions. Comparing local faces also
   rejects a mirrored corner. Each basis must take its home position to its slot.
2. After inventory succeeds, use the U/D sticker as the reference for each edge
   touching U/D, otherwise F/B. Select the slot reference by the same rule.
   A mismatch counts as one flip. The total must be even.
3. For corners, locate the local Y sticker in the slot's consistently handed axis
   order. Use `(Y,X,Z)` when `x*y*z > 0` and `(Y,Z,X)` otherwise. Its zero-based
   index is the twist. The total must be zero modulo three.
4. List the home ranks occupying the edge and corner slots in canonical grid order.
   Count inversions modulo two. Each quarter turn cycles four edges and four
   corners, so both permutation parities must match.
5. Exact poses retain center spins. A quarter turn toggles permutation parity and
   the spin parity of one center. A fixed center's matrix has trace 1 exactly for
   an odd number of quarter turns. Their combined parity must match the pieces.
   Future color-only importers can choose compatible center bases after computing
   permutation parity. A color scan cannot reveal the original axial spins.

## Snapshots

Version 1 stores a JSON object with integer `version` and an array `cubies`.
Each entry has `id`, `position` with three integers and `orientation` with nine
integers. The ID fixes the home position and local sticker map under the version 1
color scheme. The basis preserves all world stickers and invisible center spins.
Changing this schema or color convention requires a new version.

Encoding validates the state and emits ascending home coordinates in X, Y, Z
order. Decoding accepts reordered entries and keys. It rejects malformed fields,
unknown IDs, unsupported versions, invalid poses and physically impossible states
with `FormatException`. Use canonical output for debugging or storage. A snapshot
contains only the committed pose. History, pending animations and camera settings
are separate.

## Solver boundary

`CubeSolver.solve(ValidatedCube)` returns `Future<List<CubeMove>>`. Import
`cube_solver.dart` for `toFacelets()`. It emits 54 letters in `URFDLB` order.
Each face uses nine outside-view stickers in row-major order, labeled by the
center matching the sticker color. Rows and columns start at zero.

| Face | Normal | Center | Row | Column |
| --- | --- | --- | --- | --- |
| U | +Y | white | 1 + z | 1 + x |
| R | +X | red | 1 − y | 1 − z |
| F | +Z | green | 1 − y | 1 + x |
| D | −Y | yellow | 1 − z | 1 + x |
| L | −X | orange | 1 − y | 1 + z |
| B | −Z | blue | 1 − y | 1 − x |

The solved output is `UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB`.
A future solver adapter should verify its face order and conventions against the
fixtures, parse returned turns and replay them to check `isSolved`. Facelets omit
axial center spins. The adapter can work without a renderer. This phase includes
no solver implementation, scan input or solver dependency.

## Verification

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub test_gpu --enable-impeller --enable-flutter-gpu --reporter expanded
```

The Phase 3 host run passed 140 regular and 10 GPU tests with clean analysis.
The suites check all 18 turns against independent facelet cycles, 324 ordered
move pairs, 128 seeded walks with validation after each move, inverses, illegal
configurations, history branching, parser diagnostics, snapshot restoration and
renderer rollback. Canvas and Scene also render restored scrambles for pixel
comparison. GPU coverage includes a 1,000-turn sequence and its inverse.
These results cover the host Flutter tester. Physical Android, iOS and browser
runs remain separate checks.

## File inventory

Paths in the first three rows are relative to `lib/features/simulator/`. Test
paths mirror that layout under `test/features/simulator/` unless otherwise shown.

| Area | Created | Modified |
| --- | --- | --- |
| `domain/models/` | — | `cube_face.dart`, `cube_layout.dart`, `cube_move.dart`, `cube_orientation.dart`, `cube_state.dart`, `cubie_state.dart` |
| `domain/services/` | `cube_history.dart`, `cube_solver.dart`, `cube_state_codec.dart`, `cube_validator.dart` | `cube_engine.dart`, `cube_move_parser.dart`, `cube_scrambler.dart` |
| `presentation/` | — | `controllers/cube_animation_controller.dart`, `widgets/simulator_controls.dart` |
| `domain/` tests | `cube_history_test.dart`, `cube_properties_test.dart`, `cube_solver_test.dart`, `cube_state_codec_test.dart`, `cube_validator_test.dart` | `cube_move_parser_test.dart` |
| Renderer tests | — | `presentation/canvas_cube_renderer_test.dart`, `presentation/cube_animation_controller_test.dart`, `test_gpu/cube_layer_rotation_test.dart` |
| Documentation | `docs/phase_3_engine.md` | `README.md` |
