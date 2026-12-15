# Rubik Studio · Phase 4

Từ Home, chọn **Play now** để mở Simulator. Nút bánh răng mở Settings ngay
cả trong lúc chơi. Learn và Scan & Solve là hai màn hình giới thiệu tính năng
sắp ra mắt. Xem [thiết kế và kiểm thử Phase 4](docs/phase_4_studio.md).

Khối Rubik 3D gồm 26 cubies độc lập, 54 sticker có độ dày, thân nhựa
bo cạnh, vật liệu PBR, ánh sáng studio và shadow. Simulator hỗ trợ orbit
360° theo chiều ngang, pinch/scroll và nút zoom, reset camera, portrait và
landscape. Engine thuần Dart hỗ trợ 18 move, phân tích chuỗi ký hiệu,
scramble, undo/redo, kiểm tra tính hợp lệ vật lý và lưu/khôi phục trạng thái
bằng JSON. Trình điều khiển animation chỉ ghi nhận move sau khi renderer
xác nhận đúng vị trí và hướng của các cubie.

Xem [quy ước Phase 3](docs/phase_3_engine.md) để biết cách dùng engine,
kiểm tra trạng thái và xuất 54 facelet theo thứ tự `URFDLB` cho solver sau này.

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

Chạy ứng dụng trên Web bằng `flutter run -d chrome`. Simulator dùng WebGL2
của Flutter Scene 0.16.0 khi khởi tạo thành công. Nếu bước khởi tạo trên Web
phát sinh lỗi, ứng dụng chuyển sang Canvas.

**Auto** là chế độ mặc định. Chạm vào ô cạnh hoặc góc, kéo dọc theo hàng
hoặc cột ngoài để xoay tầng. Viền sáng đánh dấu ô đã chạm. Khi xác định
được hướng kéo, ứng dụng hiển thị ký hiệu của nước đi và xoay tầng theo tay.
Thả sau ngưỡng 35% để hoàn thành một góc 90°. Kéo ngược về điểm bắt đầu
hoặc thả trước ngưỡng để hủy. Kéo ở nền hoặc ô tâm để xoay camera. Chụm
hoặc tách hai ngón để zoom và hủy thao tác xoay tầng đang kéo. Ứng dụng
chỉ xoay sáu tầng ngoài, bỏ qua hướng kéo mơ hồ và các lát giữa.

Mở **Manual moves** để chọn chế độ hoặc dùng nút xoay từng mặt.
**Orbit** cho phép kéo ở bất cứ đâu để xoay camera. Trong **Turn**, chọn
mặt U/D/L/R/F/B rồi kéo phải theo chiều kim đồng hồ hoặc kéo trái theo
chiều ngược lại khi nhìn từ bên ngoài mặt đã chọn. Có thể dùng ba nút của
mặt đang chọn hoặc mở **All 18 moves** ở mọi chế độ.

**Scramble** bắt đầu từ khối đã giải và trộn 20 nước. Đồng hồ chạy từ nước
đầu tiên của người chơi sau khi trộn xong và dừng khi giải được khối.
Các nút xoay đưa nước đi vào hàng đợi theo thứ tự bấm. Undo, Redo và đổi mặt
hoặc chế độ khả dụng khi khối đứng yên. **Clear queue** giữ nước đang chạy
và bỏ các nước chưa bắt đầu. **Reset cube** xóa lịch sử, đặt lại đồng hồ và
đưa khối về trạng thái đã giải. **Reset view** chỉ đặt lại camera.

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

Đã kiểm tra shader, PBR, hình học, bóng đổ, camera và giao diện trong Flutter
tester có bật Impeller/GPU trên máy phát triển. Đã biên dịch bản Web release.
Cần kiểm tra thêm bản APK, thiết bị Android/iOS và trình duyệt thực tế.

## API của Flutter Scene 0.16

Phiên bản này có `Scene`, `Node`, `Mesh`, `CuboidGeometry`,
`MeshGeometry.fromArrays`, `PerspectiveCamera` và `PhysicallyBasedMaterial`.
Nó chưa có `SceneView`: viewport dùng `CustomPainter` gọi `Scene.render`
và ticker của ứng dụng. Chế độ Canvas dùng chung camera và phép xoay tầng.

## Cấu trúc ứng dụng

- `lib/app/` chứa định tuyến, giao diện dùng chung, theme và đăng ký GetIt.
- `lib/features/home/` chứa Home, hình khối minh họa và hai màn hình giới thiệu.
- `lib/features/settings/` quản lý tùy chọn và thống kê trên thiết bị.
- `features/simulator/domain/models/`: tọa độ nguyên, cubie, orientation, move
  và CubeState thuần Dart; không import Flutter hoặc renderer.
- `domain/services/` chứa move engine, parser, scramble, history, validator,
  codec và giao diện solver.
- `presentation/rendering/`: mesh bo cạnh, Scene graph, PBR, ánh sáng, shadow.
- `presentation/controllers/` điều khiển camera orbit, thao tác chạm, hàng đợi animation
  và đồng bộ trạng thái với renderer.
- `presentation/cubit/` quản lý phiên chơi, đồng hồ và vòng đời renderer.
- `presentation/widgets/`: viewport, gesture, repaint và lifecycle.
- `presentation/pages/`: bố cục studio responsive và toolbar.

Mỗi cubie có node cha riêng chứa body và các sticker. Các mesh/material được
chia sẻ để không tạo GPU resources mỗi frame. Engine lưu vị trí và orientation
bằng số nguyên. Renderer tính transform từ trạng thái đầu cho đúng 9 cubies,
không cần reparent; endpoint được dựng lại chính xác từ trạng thái đích trước
khi commit state/history. Camera chỉ thay đổi góc nhìn. Ticker dừng khi đã
ổn định và khi app xuống background. Pixel ratio render giới hạn tối đa 2 để
kiểm soát kích thước render target.

Góc dọc dừng trước hai cực để tránh camera bị lật. Có thể xem cả mặt dưới.
Chưa đo FPS và bộ nhớ trên Android, iOS và Web. Xem thêm
`docs/phase_1_runtime_checks.md`.

Chờ `Scene.initializeStaticResources()` trước khi tạo geometry/material.
Tái sử dụng tài nguyên, không tạo geometry ở mỗi frame. Orbit được tách khỏi
logical cube state. Chi tiết quy ước tọa độ nằm trong
`docs/phase_2_coordinates.md`; kết quả và checklist trong
`docs/phase_2_runtime_checks.md`.

## Chọn ô và hướng xoay

`CubePicker` dùng ma trận `getViewTransform` của camera đang hiển thị để
chiếu ngược điểm chạm thành tia trong không gian 3D. Tia cắt các mặt phẳng
hướng về camera ở độ cao sticker riêng của từng renderer. Vị trí giao điểm
cho biết ô trên mặt và cubie đang chiếm ô đó trong `CubeState`. Vùng nhận
chạm rộng hơn sticker một chút để dễ thao tác trên điện thoại.

Với pháp tuyến mặt chạm `n` và pháp tuyến tầng ngoài `a`, hướng kéo thuận
trên mặt là `n × a`. Picker chiếu hai hướng khả dĩ lên màn hình, chọn hướng
gần nhất và khóa trục sau khi kéo đủ xa. `CubeTouchController` gửi nước đi
cho `CubeAnimationController` để dùng chung cơ chế preview, hoàn tất và
hoàn tác với các nút điều khiển. Không cần thêm collider hay thư viện vật lý.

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
