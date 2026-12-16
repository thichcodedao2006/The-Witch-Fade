# The Witch Fade – Màn hình Loading (hoàng hôn, lâu đài)

Dựng lại từ ảnh mẫu `Pixel Sunset Castle Loading Screen.png`. Khung thiết kế 1920×1080 như các màn UI khác; `Screen` được `TWFUI.fit_control()` thu về viewport 480×270.

Ảnh nền và UI được **tách riêng**: tranh không còn chữ, khung hay thanh tải. Toàn bộ UI là node Godot (NinePatchRect, Label, TextureProgressBar) đặt chồng lên nền, chữ do engine vẽ nên đổi nội dung thoải mái.

## Tệp
```
ui/scenes/loading/
├── loading_screen.tscn          scene màn hình loading ★
├── loading_progress_bar.tscn    thanh tiến độ (scene riêng, dùng lại được ở chỗ khác)
└── README_Loading.md            tài liệu này
ui/scripts/loading/
├── loading_screen.gd            TWFLoadingScreen – chữ, mẹo xoay vòng, nạp scene nền, fade
├── loading_progress_bar.gd      TWFLoadingBar    – khung, phần đã nạp, tia sáng, chữ %; chạy mượt tới giá trị thật
└── loading_world.gd             TWFLoadingWorld  – mây trôi, cối xay quay, lửa, chim bay, camera trôi
ui/shaders/loading/
├── loading_window_flicker.gdshader   đèn cửa sổ nhấp nháy (cộng sáng)
└── loading_scroll.gdshader           dải sương trôi ngang
assets/ui/Man_06_Loading/
├── 01_NenCanh/   LD_BG_Sky.png  (tranh đã xoá UI và xoá các đám mây chính; trời được vá liền)
│                 LD_BG_Land.png (núi, lâu đài, làng, cây, phù thủy; trời trong suốt → mây trôi phía sau)
│                 native_480/    cùng 2 ảnh ở độ phân giải gốc 480×270 (pixel 1:1 với viewport)
├── 02_UI/        LD_UI_Panel (9-slice, lề 30) · LD_UI_OrnamentTop · LD_UI_OrnamentSide
│                 LD_UI_BarFrame (3-slice, lề 56) · LD_UI_BarFill · LD_UI_BarSpark
│                 LD_UI_Star · LD_UI_IconBook · LD_UI_LogoShade
└── 03_HieuUng/   LD_FX_SkyCloud_01..08 (mây tách từ tranh, đúng vị trí gốc) · LD_FX_Cloud_01..04 (mây xa vẽ mới) · LD_FX_WindmillBlades · LD_FX_Flame (6 khung) · LD_FX_Glow
                  LD_FX_WindowGlow (mặt nạ cửa sổ sáng) · LD_FX_Mist · LD_FX_Firefly · LD_FX_Ember · LD_FX_Bird (4 khung)
```
Logo góc trên phải dùng lại `assets/ui/Man_05_MenuChinh/03_Nut/MM_Title_Logo.png`.

## Thế giới chuyển động (thứ tự lớp trong `Background/World`)
1. **Sky**: bầu trời đã xoá mây chính (mặt trời và vài dải mây mỏng gần chân trời vẫn giữ).
2. **FarClouds**: 4 đám mây xa mờ, trôi chậm sang phải rồi quay vòng.
3. **SkyClouds**: 8 đám mây tách từ tranh (đám mây lớn góc phải, các dải mây quanh lâu đài và mặt trời). Mỗi đám **đung đưa qua lại** quanh vị trí gốc, lệch nhịp nhau và nhấp nhô nhẹ, giống ảnh GIF. Vị trí nhảy theo từng pixel gốc (`cloud_pixel_snap = 4`); đặt 0 để trôi mượt.
4. **Birds**: 2 con chim vỗ cánh bay ngang trời theo nhịp ngẫu nhiên, cũng nằm sau lâu đài.
5. **Land**: núi, lâu đài, làng, cây, phù thủy (trời trong suốt).
6. **WindowGlow**: các cửa sổ sáng nhấp nháy như ánh nến, mỗi cụm một nhịp.
7. **Mist**: dải sương mờ trôi qua thung lũng rừng.
8. **Windmill**: cánh quạt cối xay vẽ lại, quay liên tục. Cánh cũ trong tranh đã được xoá.
9. **FlameGlow, Flame, Embers**: ngọn lửa trên tay phù thủy bập bùng (6 khung), quầng sáng nhấp nháy, tàn lửa bay lên.
10. **Fireflies**: đom đóm lập loè trên đồi cỏ và trong làng.
11. Cả lớp World zoom và lắc ngang rất chậm (chu kỳ 24 giây), tạo cảm giác camera đang trôi.

Chỉnh ở export của node `World`: `sway_amplitude` / `sway_period` / `sway_bob` (mây đung đưa), `cloud_speed` (mây xa), cối xay, lửa, chim, camera và ở material của `WindowGlow` / `Mist`.

## Cách dùng trong code
```gdscript
const LOADING := preload("res://ui/scenes/loading/loading_screen.tscn")

var ls: TWFLoadingScreen = LOADING.instantiate()
get_tree().root.add_child(ls)          # hoặc đặt dưới một CanvasLayer cao
ls.set_info("CHƯƠNG I", "Vùng đất Mộc")
var packed := await ls.load_scene_threaded("res://levels/level1/wood.tscn")
get_tree().change_scene_to_packed(packed)
await ls.close()                       # mờ dần rồi tự queue_free
```
- `set_progress(0..1)`: dùng khi tự tính tiến độ. Thanh đuổi theo mượt.
- Thanh tiến độ dùng riêng ở chỗ khác: instance `loading_progress_bar.tscn` rồi gọi `set_target(v)` (mượt) hoặc `snap_to(v)` (nhảy ngay); có signal `filled` khi đầy. `show_percent` để ẩn/hiện chữ %.
- `min_display_time` giữ màn hình ít nhất 1,2 giây để không loé lên rồi tắt.
- Mẹo đổi lần lượt sau mỗi `tip_interval` giây (mảng `tips` trong Inspector).
- Mở `loading_screen.tscn` rồi bấm **F6**: thanh tự chạy 0→100% lặp lại để xem thử.

## Việc cần làm trong Editor
1. Mở dự án để Godot import ảnh mới và tạo `.uid` cho script/shader. Scene chỉ tham chiếu theo đường dẫn; lưu lại scene một lần để Godot ghi uid.
2. Kiểm tra import của ảnh trong `Man_06_Loading` (Filter tắt là đúng, vì dự án mặc định Nearest). `LD_FX_Glow` dùng filter Linear qua node, không cần sửa.
3. **Gắn vào luồng game (chưa làm):** `GameManager.start_game()` và `change_area()` hiện đang fade đen rồi `_wait_threaded_scene()`. Muốn thay màn đen bằng màn hình này thì sửa `game_manager.gd`, gọi `instantiate` như đoạn code trên trong lúc chờ nạp. Mình chưa sửa vì file đó ngoài phạm vi yêu cầu. Bảo mình nếu muốn gắn luôn.
4. Muốn đổi tranh cho vùng khác: thay texture `Sky` và `Land`, rồi kéo lại vị trí `Windmill`, `Flame`, `FlameGlow`, `Embers`, hoặc ẩn chúng đi. `WindowGlow` cần mặt nạ riêng cho tranh mới.

## Ghi chú
- Tranh gốc là pixel art lưới 480×270 phóng ~3,48 lần. Nền được lấy mẫu lại về đúng lưới 480×270, rồi phóng ×4 (Nearest) lên 1920×1080, nên pixel khớp hoàn toàn với viewport của game.
- Phần nền từng bị khung UI che (đáy màn hình) được vẽ bù tự động: trông như sương tối trên mặt đất, không có chi tiết nhà cửa. Bình thường UI che kín vùng này.
- Mây trong tranh được tách theo màu so với nền trời xung quanh, rồi vá trời bằng màu nội suy và dither nhẹ. Mây xa, cánh cối xay, ngọn lửa, chim, đom đóm, sương được vẽ mới bằng code theo bảng màu của tranh.
