# rubik_resolve_easy

Rubik 3D simulator Phase 2: 26 cubies độc lập, 54 sticker có độ dày, thân nhựa
bo cạnh, vật liệu PBR, ánh sáng studio và shadow. Màn hình chính hỗ trợ orbit
360° theo chiều ngang, pinch/scroll và nút zoom, reset camera, portrait và
landscape. Engine thuần Dart hỗ trợ 18 move, animation xoay tầng, queue,
scramble, undo/redo và lịch sử.

## SDK và renderer

- Giữ nguyên **Flutter 3.44.0 stable / Dart 3.12.0**.
- Pin chính xác **flutter_scene 0.16.0**. Các bản 0.17.0 và 0.20.0 đã thử
  không biên dịch được renderer native trên SDK này vì thiếu API Flutter GPU.
- `pubspec.lock` resolve `flutter_gpu_shaders 0.4.5`, `hooks 2.0.2` và
  `vector_math 2.2.0`. Giữ lockfile để tái lập dependency.
- Không bật Dart Data Assets. Material hook dùng `MaterialAssetMode.legacyOnly`.
- Shader dựng bằng compiler của SDK đang dùng thông qua hook của package.

Không chạy lệnh nâng SDK hoặc đổi channel cho cấu hình này. Nếu nâng package
về sau, phải chạy lại cả kiểm tra biên dịch lẫn kiểm tra GPU thực.

## Chạy ứng dụng

```sh
flutter pub get
flutter run --enable-flutter-gpu --enable-impeller
```

Chạy ứng dụng trên Web bằng `flutter run -d chrome`.

Chế độ **Orbit** giữ thao tác camera của Phase 1. Để xoay tầng, chọn mặt
U/D/L/R/F/B rồi chọn **Turn**: kéo phải để clockwise, kéo trái để prime.
Thả trước ngưỡng 35% hoặc kéo trở lại tâm để hủy; pointer cancel cũng phục hồi
trạng thái trước đó. Chiều clockwise được nhìn từ bên ngoài mặt đã chọn.
Có thể dùng ba nút của mặt đang chọn hoặc mở **All 18 moves**.

Panel điều khiển có thể cuộn: Reset cube, Scramble (20 move), Undo, Redo và
Clear queue. Các nút move được xếp hàng theo thứ tự bấm. Undo/Redo và đổi mặt/
chế độ chỉ khả dụng khi idle. Clear queue giữ move đang chạy và bỏ các move
chưa bắt đầu. Reset cube hủy toàn bộ công việc, xóa history và đưa về solved;
Reset view chỉ đưa camera về góc mặc định.

Android và iOS đã bật Flutter GPU trong manifest/plist để ứng dụng dùng được
GPU khi mở từ launcher. Giữ Impeller bật khi chạy ứng dụng.

Trên Android, ứng dụng kiểm tra backend đang chạy trước khi khởi tạo
`flutter_scene`. Với Vulkan, ứng dụng giữ vật liệu PBR và bóng đổ. Với OpenGL ES,
Skia hoặc khi không xác định được backend, ứng dụng dùng Canvas để vẽ các mặt
khối theo phối cảnh 3D. Ánh sáng đơn giản hơn, vẫn có orbit, zoom, xoay tầng
và lịch sử. Trong bản debug, dòng `Rubik Studio using Android Canvas renderer`
cho biết ứng dụng đã chọn chế độ tương thích.

Trên Flutter 3.44.0, Flutter GPU có thể làm tiến trình dừng với lỗi
`Float uniform should have a float type` khi Impeller dùng OpenGL ES.
`shaders/android_backend.frag` cung cấp tên uniform riêng cho từng nhóm backend.
Ứng dụng chỉ đọc tên này trước khi chọn renderer. Sau khi thêm shader, dừng
hẳn ứng dụng và chạy lại lệnh `flutter run` ở trên để đóng gói asset mới.

## Kiểm thử renderer

Kiểm tra mặc định: cấu trúc cube, topology mesh, camera, layout UI và shader assets:

```sh
flutter analyze --no-pub
flutter test --no-pub
```

Kiểm tra GPU chạy riêng vì cần môi trường có Impeller và GPU:

```sh
flutter test --no-pub test_gpu \
  --enable-impeller --enable-flutter-gpu --reporter expanded
```

Test đọc pixel thực để kiểm tra cuboid Unlit/PBR, cube hoàn chỉnh, các góc nhìn
đối diện và shadow. Widget test GPU kiểm tra drag, pinch, scroll, nút zoom/reset,
lifecycle và layout ngang/dọc. Test sẽ thất bại nếu không có GPU; không tự bỏ qua.
Ảnh kiểm tra nằm trong `build/phase1_preview/` và `build/phase2_preview/`.

Entry point độc lập để kiểm tra trên thiết bị/trình duyệt:

```sh
# Android hoặc iOS: chọn ID từ flutter devices.
flutter run -d <device-id> --enable-flutter-gpu --enable-impeller \
  -t tool/scene_smoke.dart

# Web dùng backend WebGL2, không dùng cờ native GPU.
flutter run -d chrome -t tool/scene_smoke.dart
```

Trên Android, bài kiểm tra GPU này yêu cầu Vulkan và hiển thị thông báo nếu
backend không tương thích. Kết quả mong đợi trên máy tương thích là một khối
hộp màu đỏ có ánh sáng, camera tự orbit.
Đây là probe renderer, chưa phải cube simulator. Kiểm tra thêm mở lại từ
launcher, resize và background/resume trên từng nền tảng.

Đã xác minh trên máy phát triển bằng Flutter tester có bật Impeller/GPU:
biên dịch native, shader assets, PBR, geometry, shadow và camera đều đạt. Android,
iOS và Web cần kiểm chứng runtime riêng; kết quả host không thay thế kiểm
thử thiết bị thực. Môi trường agent hiện chặn một số thao tác ghi cache SDK,
telemetry và kết nối thiết bị, nên chưa xác minh được build APK/Web tại đây.

## API của Flutter Scene 0.16

Phiên bản này có `Scene`, `Node`, `Mesh`, `CuboidGeometry`,
`MeshGeometry.fromArrays`, `PerspectiveCamera` và `PhysicallyBasedMaterial`.
Nó chưa có `SceneView`: viewport dùng `CustomPainter` gọi `Scene.render`
và ticker của ứng dụng. Chế độ Canvas dùng chung camera và phép xoay tầng.

## Cấu trúc ứng dụng

- `lib/app/`: app, theme và GetIt factory.
- `features/simulator/domain/models/`: tọa độ nguyên, cubie, orientation, move
  và CubeState thuần Dart; không import Flutter hoặc renderer.
- `domain/services/`: move engine, notation parser và scramble generator.
- `presentation/rendering/`: mesh bo cạnh, Scene graph, PBR, ánh sáng, shadow.
- `presentation/controllers/`: camera orbit, animation queue và history.
- `presentation/cubit/`: loading, ready, failure và vòng đời renderer.
- `presentation/widgets/`: viewport, gesture, repaint và lifecycle.
- `presentation/pages/`: bố cục studio responsive và toolbar.

Mỗi cubie có node cha riêng chứa body và các sticker. Các mesh/material được
chia sẻ để không tạo GPU resources mỗi frame. Engine lưu vị trí và orientation
bằng số nguyên. Renderer tính transform từ trạng thái đầu cho đúng 9 cubies,
không cần reparent; endpoint được dựng lại chính xác từ trạng thái đích trước
khi commit state/history. Camera chỉ thay đổi góc nhìn. Ticker dừng khi đã
ổn định và khi app xuống background. Pixel ratio render giới hạn tối đa 2 để
kiểm soát kích thước render target.

Giới hạn: góc dọc giới hạn trước hai cực để tránh camera bị lật; vẫn xem được
cả mặt dưới. Chỉ có dark theme. Chưa đo FPS/memory trên Android/iOS/Web, chưa
cam kết hiệu năng production. Xem `docs/phase_1_runtime_checks.md`.

Chờ `Scene.initializeStaticResources()` trước khi tạo geometry/material.
Tái sử dụng tài nguyên, không tạo geometry ở mỗi frame. Orbit được tách khỏi
logical cube state. Chi tiết quy ước tọa độ nằm trong
`docs/phase_2_coordinates.md`; kết quả và checklist trong
`docs/phase_2_runtime_checks.md`.

## Asset tùy chọn

Prototype cubies dựng procedural không cần file model. Nếu nhập GLB, thêm
đường dẫn nguồn vào `modelPaths` trong `hook/build.dart`. Ví dụ
`assets/cube.glb` được `buildModels` chuyển thành `build/models/cube.model`.
Các model nguồn cần tên file khác nhau vì output dùng basename.

```yaml
flutter:
  uses-material-design: true
  assets:
    - build/models/cube.model
```

Sau khi khởi tạo tài nguyên Scene, nạp bằng:

```dart
import 'package:flutter_scene/scene.dart' as scene;

final model = await scene.Node.fromAsset('build/models/cube.model');
```

Không dùng `buildScenes`, `SceneAssetMode`, `loadScene`, `.fsceneb` hoặc
`generatedTree`: các API/format này không thuộc cấu hình 0.16 đang pin.

Material `.fmat` được tìm trong `materials/`. Khi có material nguồn, thêm
các output tương ứng vào `flutter.assets`:

```yaml
    - build/shaderbundles/materials.shaderbundle
    - build/shaderbundles/materials.fmat.json
```

Chỉ khai báo file khi có nguồn tạo ra nó. Chế độ legacy dùng đường dẫn shader
bundle/metadata tường minh thay cho `loadFmatMaterial` qua Data Assets.
