# Phase 1 runtime checks

SDK: Flutter 3.44.0 stable / Dart 3.12.0. Renderer: flutter_scene 0.16.0.
The existing app build hook remains on legacy material assets.

## Reproduce

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub test_gpu --enable-impeller --enable-flutter-gpu --reporter expanded
flutter run --enable-flutter-gpu --enable-impeller
```

The app opens directly to Rubik Studio. Drag or double-tap the cube viewport,
pinch with two fingers, scroll with a mouse, or use the zoom/reset controls.
Horizontal orbit is unrestricted. Vertical orbit stops short of the poles.

## Host verification

- Pure domain tests: exactly 26 cubies (8 corners, 12 edges, 6 centers), 54
  outward stickers, nine stickers of each correctly paired color.
- Geometry tests: nondegenerate triangles, outward normals, correct winding,
  exact body bounds and nonzero sticker depth.
- Camera tests: bounded zoom/pitch, full horizontal orbit, nearest-arc reset,
  smoothing independent of display refresh rate.
- Widget tests: responsive loading/error UI and retry without rendering a
  replacement cube.
- Real GPU tests: full cube at opposing camera poses, colors, visible shadow
  differences, and app interactions using the actual Scene renderer.
- Native GPU preview artifacts: `build/phase1_preview/*.png`.

## Device checks still required

Host Flutter tester rendering does not establish Android, iOS or browser
runtime support. This environment restricts SDK-cache/telemetry writes and
device services, so device builds/runtime and profile measurements must be
verified separately.

On Android and iOS, check cold launch from the launcher, background/resume,
repeated screen open/close, and both device orientations. Flutter GPU is
enabled through Android manifest/iOS plist; Impeller is still required.

On Web, run `flutter run -d chrome`. Check WebGL2 availability, mouse/trackpad
and touch controls, resizing and both orientations. No native GPU flags are
needed for the browser backend. The PWA manifest permits either orientation.

Measure frame time and memory in profile/release on real target devices before
choosing final shadow quality or raising the render pixel-ratio cap. No mobile
FPS target is claimed from host tests alone.

## Scope

Phase 1 changes only the camera pose. Face moves, scrambling, undo/redo,
solver, learning, scanning and persistence belong to later phases. Separate
cubie parent nodes prepare the scene graph for layer animation without using
floating-point animated poses as logical cube state.
