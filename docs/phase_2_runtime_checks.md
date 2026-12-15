# Phase 2: layer rotation and synchronization

Flutter 3.44.0 / Dart 3.12.0 / flutter_scene 0.16.0 are unchanged. No new
dependencies. The Phase 1 build hook, geometry, materials and orbit controller
are preserved. Coordinate audit: [phase_2_coordinates.md](phase_2_coordinates.md).

## Architecture

`CubeEngine` is a pure function from immutable CubeState + CubeMove to a new
CubeState. Positions and local-to-world orientation bases are integers; sticker
colors remain attached to each stable cubie identity. Parser accepts standard
whitespace-separated notation. Scrambler generates 20 moves by default and
excludes consecutive moves on the same face. This is not a WCA random-state
scramble generator or a scanned-state parity validator.

`CubeAnimationController` owns committed state, the ordered queue, active turn
and history stacks. It computes the candidate state before animation. The
renderer previews `R(angle) * startTransform`; then it assigns exact endpoint
matrices, checks all 26 nodes, and only then commits logical state/history.
Default quarter-turn duration is 240 ms; double turns use 360 ms. Duration is
configurable through `quarterTurnDuration`. Easing is smoothstep.

Cancellation restores the committed pose. Preview/endpoint failures discard
pending work and attempt rollback. If rollback fails, moves are blocked and
the viewport stops painting the graph before switching to failure/retry UI.
Undo/redo use the same animation path and update their stacks only on commit.
A newly committed normal move clears redo. History and state are in memory.

The viewport advances both camera and cube from its existing ticker. Idle work
and backgrounding stop it. An interrupted drag is cancelled; an active queued
turn pauses in the background and continues on resume.

## Controls

- Orbit: original drag/pinch/wheel camera gestures.
- Turn: choose U/D/L/R/F/B, then drag horizontally. Right is clockwise from
  outside that chosen face; left is prime. This explicit selection avoids
  ambiguous picking on projected stickers. No automatic 3D face hit testing.
- Releasing beyond 35% completes a quarter turn; otherwise it returns. Drag
  back to the start or cancel the pointer to cancel a preview safely.
- Selected-face buttons and expandable All 18 moves can queue a sequence.
- Scramble displays its notation. Undo/redo wait for idle; Clear queue lets the
  active move finish. Reset cube immediately cancels work and clears history.
- Controls scroll independently in portrait and within the landscape sidebar.
  Reset view affects only the camera.

## Reproduce

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub test_gpu --enable-impeller --enable-flutter-gpu --reporter expanded
flutter run --enable-flutter-gpu --enable-impeller
# Browser backend:
flutter run -d chrome
```

## Acceptance evidence on the host GPU

Final verification: **82 regular tests and 9 GPU tests passed**, including all
original Phase 1 tests. Formatter completed and static analysis reported no
issues. The GPU suite also injects an unrecoverable real renderer failure and
checks that the graph is hidden, retry UI appears, and state/history do not
commit the failed move.

| Criterion | Verification |
| --- | --- |
| All six faces, prime and double | Independent corner/edge/sticker fixtures; all 18 engine and renderer endpoints |
| Real layer animation | R mid-turn position/basis fixture, exactly 9 changed cubie nodes, before/mid/after pixel readbacks |
| Exact grid/orientation endpoints | Integer matrices and renderer.matches after each of 1,000 turns and their reverse inverses |
| Consecutive moves without corruption | Ordered queue, mixed-face sequences and seeded invariant tests |
| Scramble | Valid notation, no consecutive same face, executed state verified with engine |
| Undo/redo | Inverse/original animation, branch clearing, cancellation preserving both stacks |
| Camera preservation | Existing orbit tests plus Turn gesture checks with unchanged camera pose |
| Engine/render synchronization | Atomic commits, rollback tests, real app queue/reset/history checks |
| Gesture/lifecycle safety | Short-drag cancel, pointer cancellation, paused transform freeze and resume |
| Phase 1 regression | Original tests retained in regular and GPU suites |
| Static checks | Formatter and flutter analyze --no-pub |

GPU previews are generated in `build/phase2_preview/`: R before, 45-degree
preview, endpoint and restoration; one endpoint for each face; stress-test
start/end. These use the real renderer rather than replacement cube images.

## Files

Created production files under `lib/features/simulator/`:

- `domain/models/cube_move.dart`
- `domain/models/cube_orientation.dart`
- `domain/models/cubie_state.dart`
- `domain/models/cube_state.dart`
- `domain/services/cube_engine.dart`
- `domain/services/cube_move_parser.dart`
- `domain/services/cube_scrambler.dart`
- `presentation/controllers/cube_animation_controller.dart`
- `presentation/widgets/simulator_controls.dart`

Modified existing production files:

- `presentation/rendering/cube_3d_renderer.dart`
- `presentation/cubit/simulator_cubit.dart`
- `presentation/cubit/simulator_state.dart`
- `presentation/widgets/cube_viewport.dart`
- `presentation/pages/simulator_page.dart`

Added tests: `cube_engine_test.dart`, `cube_move_parser_test.dart`,
`cube_animation_controller_test.dart`, `simulator_controls_test.dart`,
`test_gpu/cube_layer_rotation_test.dart`, and
`test_gpu/cube_layer_interaction_test.dart`. README and Phase 2 documents
describe the current behavior.

## Platform limits and next checks

Actual pixels and interactions were verified with the macOS host Flutter tester
using Impeller/Flutter GPU. Device discovery is blocked here by SDK cache write
permissions, so Android/iOS launch and browser runtime remain unverified.

- Android: verify on SM A715F, including cold launcher start, repeated moves,
  orientation changes and background/resume. Manifest GPU opt-in is retained.
- iOS: verify device support, Impeller/GPU startup and lifecycle on hardware;
  plist GPU opt-in is retained.
- Web: verify WebGL2, pointer/touch input and resizing without native GPU flags.

Profile frame time and memory on each target before production performance
claims. No solver, scanner, learning system or backend was added.
