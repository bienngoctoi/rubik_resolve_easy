# Rubik Studio · Phase 4

## Kiến trúc và điều hướng

Khi rà soát Phase 3, dự án đã có engine Dart, 18 nước xoay, parser,
validator, bộ trộn, lịch sử bất biến, codec và giao diện cho solver.
Bộ chọn ô theo camera và thao tác xoay trực tiếp cũng đã có sẵn. Ứng dụng
mở thẳng Simulator. Cubit giữ renderer và controller trong trạng thái UI.
Chưa có Home, Settings, điều hướng giữa các màn hình hay phiên bấm giờ.

- `RubikApp` dùng Navigator của Material. Home dẫn đến Simulator, Settings,
  Learn và Scan & Solve. Hai mục cuối có nhãn Coming soon. Home dùng
  `CanvasCubeRenderer` cho hình minh họa và chỉ tạo Scene khi mở Simulator.
- GetIt cấp một `SettingsCubit` dùng chung và một `SimulatorCubit` cho mỗi
  lần vào Simulator. Mở Settings từ Simulator giữ nguyên khối và camera.
  Quay về Home giải phóng renderer, controller và đồng hồ.
- `SimulatorState` tham chiếu lịch sử đã được renderer xác nhận. Widget theo
  dõi từng phần trạng thái. Đồng hồ cập nhật mỗi 100 ms, tách khỏi viewport.
  `CubeEngine`, `Cube3DRenderer`, camera orbit và hook shader được giữ nguyên.
- Màn hình dọc đặt điều khiển dưới khối. Màn hình ngang đủ rộng đặt chúng
  bên cạnh. Bảng **Manual moves** có thể thu gọn và hỗ trợ cả 18 nước.

## Quy ước phiên chơi

1. **Scramble** đưa khối về trạng thái đã giải rồi trộn 20 nước hợp lệ.
   Dòng Scramble đọc từ đầu. History hiển thị tối đa 40 nước gần nhất,
   ưu tiên nước cuối cùng. Có thể cuộn ngang cả hai dòng.
2. Khi trộn xong, nước đầu tiên được chấp nhận của người chơi bắt đầu
   tính giờ. Xem trước rồi hủy, kéo camera và zoom đều không bắt đầu giờ.
   Trộn dở hoặc hoàn tác vào chuỗi trộn làm mất lượt tính giờ.
3. Bộ đếm trong phiên theo lịch sử hiện tại, loại trừ nước trộn. Một lần
   xoay 180° tính một nước. Undo và Redo dịch chuyển bộ đếm. **Reset cube**
   hoặc trộn mới đưa đồng hồ và bộ đếm về 0. Đồng hồ tính cả thời gian ở
   Settings và lúc ứng dụng ở nền trong một lượt đang chạy.
4. Khi khối trở về trạng thái đã giải, đồng hồ dừng. Thành tích chỉ ghi
   nhận khi người chơi kết thúc lượt có tính giờ bằng một nước trực tiếp
   hoặc nút xoay. Tổng nước tích lũy loại trừ trộn, Undo và Redo.
5. `SharedPreferencesAsync` lưu cài đặt, tổng nước, tổng lượt giải và kỷ lục
   trên thiết bị. Đặt lại tùy chọn giữ thành tích. Phiên chơi dở kết thúc
   khi thoát Simulator. Tiến độ học được ẩn cho tới khi có dữ liệu.

**Auto** dùng hướng camera để chọn tầng ngoài từ ô cạnh hoặc góc. Kéo
nền hoặc tâm để xoay góc nhìn. Chụm hai ngón hủy xoay đang kéo và thay đổi
mức zoom. Có thể dùng chuột và con lăn. Khi tắt Direct drag, kéo ở mọi vị
trí đều xoay camera và bảng nút thủ công luôn khả dụng. Âm thanh và rung
sử dụng phản hồi của hệ điều hành, tùy thiết bị và thiết lập hệ thống.

## Tệp mới

- `lib/app/routes.dart` và `lib/app/widgets/studio_widgets.dart`.
- `lib/features/home/` gồm `home_page.dart`, `hero_cube.dart` và `preview_page.dart`.
- `lib/features/settings/` gồm `settings_page.dart` và `settings_cubit.dart`.
- Trong `lib/features/simulator/presentation/` có `rendering/renderer_factory.dart`
  và `widgets/session_bar.dart`.
- `test/studio_flow_test.dart`, `test/features/settings/settings_cubit_test.dart`
  và `test/features/simulator/presentation/simulator_cubit_test.dart`.
- `ios/Podfile`, `macos/Podfile` và tài liệu này.

## Tệp cập nhật

- `lib/main.dart`, `lib/app/app.dart`, `lib/app/di/injection.dart`, `lib/app/theme/app_theme.dart`.
- Trong `lib/features/simulator/presentation/` có `controllers/cube_animation_controller.dart`,
  `cubit/simulator_cubit.dart`, `cubit/simulator_state.dart`, `pages/simulator_page.dart`,
  `widgets/cube_viewport.dart` và `widgets/simulator_controls.dart`.
- `test/widget_test.dart`, `test/features/simulator/presentation/cube_touch_test.dart`,
  `test/features/simulator/presentation/simulator_controls_test.dart`,
  `test_gpu/cube_interaction_test.dart` và `test_gpu/cube_layer_interaction_test.dart`.
- `README.md`, `pubspec.yaml` và `pubspec.lock`. Thêm `shared_preferences` cho dữ liệu
  cục bộ và `package_info_plus` để đọc phiên bản đã cài.
- `web/index.html`, `web/manifest.json`, cấu hình Debug và Release trong
  `ios/Flutter/` và `macos/Flutter/`, `macos/Flutter/GeneratedPluginRegistrant.swift`,
  `linux/flutter/generated_plugins.cmake` và `windows/flutter/generated_plugins.cmake`.

## Kết quả và kiểm tra tiếp theo

- 201 kiểm thử thông thường và 10 kiểm thử GPU trên máy phát triển đều qua.
  22 ca mới bao gồm điều hướng, tùy chọn, thống kê, đồng hồ, lịch sử,
  giải phóng tài nguyên và năm cấu hình màn hình từ 320 × 568 đến 1366 × 768.
  Hệ số chữ cao nhất là 2.0. Kiểm tra định dạng và phân tích tĩnh đều đạt.
- Ảnh từ Flutter tester nằm trong `build/phase1_preview/studio_*.png` sau khi
  chạy bộ GPU theo README. Đã biên dịch Web release và gói Flutter debug cho
  Android arm64 và iOS arm64, bao gồm shader. Chưa kiểm chứng APK, ứng dụng
  iOS hoàn chỉnh, trình duyệt, tốc độ khung hình và mức sử dụng bộ nhớ.
- Ưu tiên thử Galaxy A71 chạy Android 13. Khởi động nguội, mở Simulator và
  kiểm tra log `Rubik Studio using Android Canvas renderer` nếu máy chạy
  OpenGL ES. Thử kéo, chụm, trộn, đổi giao diện, ra nền rồi quay lại và mở
  lại từ biểu tượng. Kiểm tra cả thiết bị Vulkan để so sánh hai đường vẽ.
- Trên Web, Flutter Scene 0.16.0 dùng WebGL2 ở mức thử nghiệm. Canvas thay thế
  khi khởi tạo Scene thất bại. Cần thử WebGL2 thực tế, thao tác chuột, đổi
  kích thước và lưu tùy chọn sau khi tải lại. Trên iOS, cần kiểm tra thêm
  thao tác nhiều ngón, âm thanh, rung và việc lưu dữ liệu sau khi mở lại.
