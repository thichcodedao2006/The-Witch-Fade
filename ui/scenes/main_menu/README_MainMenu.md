# The Witch Fade – Main Menu + trang Cài đặt

Khung thiết kế 1920×1080 giống các màn UI hiện có. Node `Screen` được `TWFUI.fit_control()` thu về viewport 480×270, tức đường viền xanh trong editor. Mọi thứ nằm trong khung đó và bám anchor, nên cửa sổ rộng hơn 16:9 cũng không vỡ bố cục.

## Tệp (xếp theo màn hình, giống `scenes/hud`, `scenes/quest`)
```
ui/scenes/main_menu/
├── main_menu.tscn                       Main Menu ★
└── README_MainMenu.md                   tài liệu này
ui/scenes/settings/settings_page.tscn    trang sách "Cài đặt" (dùng book_frame.tscn chung)
ui/scripts/main_menu/
├── main_menu.gd                         TWFMainMenu    – bố cục, nút, hộp xác nhận thoát, chuyển scene
├── menu_witch_caster.gd                 TWFMenuCaster  – nhân vật làm phép + quả cầu lửa động
└── menu_falling_leaves.gd               TWFMenuLeaves  – lá rơi chao lượn, lật mặt theo gió
ui/scripts/settings/
├── settings_page.gd                     TWFSettingsPage – điều khiển trang Cài đặt
└── twf_settings.gd                      TWFSettings    – lưu/áp dụng cài đặt (user://settings.cfg), không cần Autoload
ui/shaders/main_menu/menu_wind_sway.gdshader   nền lay theo gió + làm mờ
assets/ui/Man_05_MenuChinh/
├── 01_NenCanh/  MM_BG_Forest_Back.png (tranh rừng Mộc) · MM_BG_Forest_Front.png (cành lá tiền cảnh, nền trong suốt)
├── 02_HieuUng/  MM_FX_Glow · MM_FX_Flame · MM_FX_Spark · MM_FX_Leaf · MM_FX_LightRay
├── 03_Nut/      MM_Menu_HoverGlow · MM_Menu_Marker · MM_Title_Ornament
└── 04_NhanVat/  MM_Hero_Caster.png (tranh bán thân nhân vật chính, 1024×1280, nền trong suốt)
```
Tên file theo quy ước `[Màn]_[Nhóm]_[Tên].png` (MM = Main Menu). Sprite không chứa chữ; chữ do engine vẽ.

## Nội dung màn hình
- **Nền:** tranh vẽ khu rừng Mộc lúc hoàng hôn (cây sồi cổ thụ, rừng thông, lối mòn, dương xỉ, hoa dại), cùng phong cách tranh với nhân vật.
  - `MM_BG_Forest_Back.png` là cảnh chính; `MM_BG_Forest_Front.png` là cành sồi và bụi dương xỉ tiền cảnh (nền trong suốt), trôi lệch tạo chiều sâu.
  - Shader lay nhẹ theo gió (gốc đứng yên, ngọn lay), làm mờ rất nhẹ cảnh sau và mờ hơn ở tiền cảnh.
  - **Lá rơi** (`menu_falling_leaves.gd`, node `Background/Leaves` và `LeavesNear`): 8 loại lá vẽ thật trong atlas `MM_FX_Leaf.png` (mỗi ô 128 px). Lá chao lượn qua lại, xoay và lật mặt (mặt sau tối hơn), trôi theo gió có cơn gió giật. Lá xa nhỏ, chậm, ám màu nắng; vài lá gần ống kính to và nhanh hơn. Chỉnh số lượng/kích thước/gió ở export.
- **Nhân vật (cạnh phải):** tranh bán thân vẽ tay kiểu minh hoạ fantasy (nét cọ dày, ánh sáng mạnh), chiếm trọn cạnh phải, mép dưới cắt ngang hông.
  - Trang phục giữ như nhân vật trong game: mũ trùm xanh rêu, áo sơ mi kem, áo gi-lê da nâu, dây da chéo ngực, đai đỏ.
  - Hai tay xoè như móng vuốt quanh quả cầu lửa trước ngực, ánh mắt sắc và kiên định nhìn vào ngọn lửa. Tranh đã lật để nhân vật quay về phía menu.
  - Chuyển động: thở nhẹ, lắc rất nhẹ. Lửa thật (CPUParticles2D) chồng lên lửa vẽ: lớn dần khi mở màn rồi bập bùng, có tia lửa tí tách; ánh lửa hắt lên người nhấp nháy theo.
  - Toạ độ trong ảnh nằm ở export của node `Hero/Caster` (`bottom_point`, `orb_point`). Nếu thay ảnh thì chỉnh lại các giá trị này.
  - Tranh nhân vật, nền và lá được tạo bằng công cụ tạo ảnh AI rồi tách nền. Phong cách này khác với chân dung hội thoại hiện có (dạng mô hình 3D tô phẳng).
- **Bên trái:** tên game "The Witch Fade" (Grenze Gotisch), hoa văn vàng, và 3 nút **Bắt đầu chơi · Cài đặt · Thoát**.
  - Khi rê chuột hoặc chọn bằng phím: chữ sáng lên, có dấu ◆ và vệt sáng phía sau.
  - Dùng được chuột, phím ↑/↓/Enter và tay cầm.
- **Thoát:** mở hộp xác nhận "Rời khỏi trò chơi?". Esc cũng mở hộp này.
- **Cài đặt:** mở Sổ phù thủy (khung sách, panel tiêu đề, gợi ý phím như các trang khác).
  - Trang trái **Hình ảnh:** chế độ hiển thị (cửa sổ / toàn màn hình / không viền), độ phân giải, V-Sync, giới hạn FPS, độ sáng, rung màn hình.
  - Trang phải **Âm thanh:** âm lượng tổng, nhạc nền, hiệu ứng, lời thoại; tuỳ chọn tắt tiếng khi rời cửa sổ.
  - Nút **Mặc định** và **Xong**. Thay đổi có hiệu lực ngay và được lưu khi đóng sổ.

## Việc cần làm trong Editor
1. **Xoá 6 file cũ** còn sót ở vị trí trước (mình không xoá được từ xa; các file này đã được làm rỗng để không trùng `class_name`):
   `ui/scripts/main_menu.gd`, `ui/scripts/menu_witch_caster.gd`, `ui/scripts/settings_page.gd`, `ui/scripts/twf_settings.gd`, `ui/shaders/menu_wind_sway.gdshader`, `ui/README_MainMenu.md`.
   Sau đó mở dự án để Godot import ảnh mới và tạo `.uid` cho script/shader mới.
2. **Đặt Main Menu làm scene khởi động.** Mình chưa sửa `project.godot` theo CONSTRAINTS. Vào *Project Settings → Application → Run → Main Scene* và chọn `res://ui/scenes/main_menu/main_menu.tscn`.
   - Nút "Bắt đầu chơi" mở `res://levels/level1/wood.tscn`. Đổi scene này ở export `start_scene` của node `MainMenu`.
3. **(Tuỳ chọn) Âm thanh:**
   - Gán `menu_music`, `hover_sound`, `click_sound` trong Inspector của `MainMenu`.
   - Các bus `Music` / `SFX` / `Voice` được tạo lúc chạy nếu chưa có. Để thanh trượt điều khiển âm thanh trong game, đặt `bus` của các AudioStreamPlayer tương ứng.
   - Muốn thấy các bus trong editor thì tạo Audio Bus Layout có 3 bus này (cần sửa `audio/buses/default_bus_layout`, nên chưa làm).
4. **(Tuỳ chọn) Rung màn hình:** trong `ScreenFX`, kiểm tra `TWFSettings.get_value("video", "screen_shake")` trước khi rung.
5. Độ sáng tự áp vào mọi `WorldEnvironment` (`adjustment_brightness`) sau khi Main Menu chạy. Không cần thêm gì.
6. Muốn đổi nền: thay texture của `Screen/Background/Back` (và `Front` nếu cần). Shader sẽ tự lay và làm mờ nhẹ ảnh đó.
