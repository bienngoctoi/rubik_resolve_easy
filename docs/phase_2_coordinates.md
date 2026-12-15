# Phase 2 coordinate and animation audit

The Phase 1 renderer and CubeFace define a right-handed grid: +X right/red,
+Y up/white, +Z front/green. Opposite faces are left/orange, down/yellow and
back/blue. Positions are integer triples in [-1, 1], excluding the core.
Authored identities `cubie_x_y_z` never change when a cubie moves.

Clockwise notation is viewed from outside the selected face toward the origin.
The exact clockwise position/normal transforms are:

| Move | Layer | Right-hand angle | New (x,y,z) |
| --- | --- | --- | --- |
| R | x=+1 | -90° about +X | (x,z,-y) |
| L | x=-1 | +90° about +X | (x,-z,y) |
| U | y=+1 | -90° about +Y | (-z,y,x) |
| D | y=-1 | +90° about +Y | (z,y,-x) |
| F | z=+1 | -90° about +Z | (y,-x,z) |
| B | z=-1 | +90° about +Z | (-y,x,z) |

The same signed integer rotation acts on the cubie's local-to-world orientation
basis. It remains one of the 24 proper cube rotations (determinant +1).
Authored sticker colors stay attached to the cubie; world sticker normals come
from transforming their authored normals through that basis.

Scene 0.16 supports add/remove and localTransform assignment. A temporary
parent is unnecessary: preview matrices are R(angle) * T(startPosition) * O.
They are rebuilt from the committed start state every frame. Final matrices
are rebuilt as T(targetIntegerPosition) * targetIntegerOrientation. The setter
invalidates Scene's cached transforms. Geometry, materials and camera are reused.

Atomic execution computes the next state, previews the turn, assigns and checks
exact final matrices, then commits state/history. Cancellation restores the last
committed state. A failed restore stops accepting moves. Only one turn runs;
pending moves are processed in order, and clearing pending moves lets the active
turn complete. Undo/redo are available when idle and animate through this path.

Validation proceeds through independent per-face fixtures, inverse/four-turn/
double-turn properties, long-sequence invariants, queue/history/cancellation
tests, and real GPU captures of intermediate and final layer rotations.
