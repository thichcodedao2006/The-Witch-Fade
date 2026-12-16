# Câu đố ghép tranh trượt Mộc Hươu — Hang Người giữ lễ (MQ-MOC-06B)

Ngày: 2026-12-16 · Nhánh: `feat/new-quest`

## 1. Mục đích

Thay câu đố 4 bệ đá xoay biểu tượng sinh trưởng trước cánh cửa cổ (Khoang 2) bằng trò **ghép tranh trượt 3×3**.
Lý do (cách hiểu của Claude, người dùng không phản bác): câu đố bệ đá quá dễ vì đáp án khắc sẵn trên bia; còn tranh Mộc Hươu thì gắn cánh cửa với vị thần mà các nghi lễ dâng lên.

Ảnh của bức tranh là ảnh Mộc Hươu người dùng gửi (582×600, RGB).

## 2. Mục tiêu / Không làm / Phải tránh

**Mục tiêu**
- Hai bức tranh trên vách, hai bên cánh cửa đá:
  - **Bên trái là tranh gốc.** Tương tác vào sẽ mở panel xem tranh cỡ lớn, chỉ để ngắm.
  - **Bên phải là chỗ giải.** Tương tác vào sẽ mở panel ghép tranh 3×3.
- Khung tranh bên phải trên vách luôn hiện đúng thứ tự các mảnh lúc đó, có 1 ô trống. Giải xong thì khung sáng lên.
- Ghép xong thì cửa mở giống hiện nay: rung màn hình, cửa hạ xuống, hiện thông báo, đặt cờ `moc.cave.door_opened`, phát tín hiệu `door_opened`.

**Không làm**
- Panel ghép tranh không có ảnh gốc thu nhỏ, không đếm số bước, không có chữ hướng dẫn (người dùng đã chốt).
- Không lưu thứ tự các mảnh đang ghép dở vào save, cũng không giữ khi đổi scene. Vào lại hang thì bắt đầu lại từ thứ tự xáo cố định.
- Không đổi logic quest MQ-MOC-06B và hành vi NPC Người giữ lễ.

**Phải tránh** (dù chạy được cũng coi là hỏng)
- Thứ tự xáo không giải được, hoặc vừa mở ra đã ở trạng thái giải xong.
- Phím bấm lọt xuống game khi panel đang mở: nhân vật đi lại, mở Sổ hoặc Bản đồ, dùng vật phẩm nhanh, Esc mở menu cài đặt.
- Load save đã mở cửa mà cửa đóng lại, hoặc tranh bên phải vẫn tương tác được.

## 3. Ràng buộc

- Godot 4.7, renderer GL Compatibility nên shader phải chạy được trên Compatibility.
- Hang do tool `tools/build_ritual_keeper_cave.gd` dựng ra. **Người dùng chọn: sửa tool rồi chạy lại.** Chạy lại sẽ ghi đè `levels/level1/ritual_keeper_cave.tscn`, `scenes/objects/ritual_cave/ritual_cave_entrance.tscn` và mesh, texture trong `assets/meshes/ritual_cave/`.
- Người dùng đồng ý (khi chọn cách 1) cho: tạo 2 file `.tscn` panel mới, sửa `ui/scenes/hud/hud.tscn` để thêm panel và binder, thêm signal vào EventBus.
- Giữ nguyên tên node `AncientDoorPuzzle`, cờ `moc.cave.door_opened` và signal `door_opened`, vì `RitualCaveKeeperController.door_puzzle` và `mq_moc_06b.tres` đang dựa vào chúng.
- Không tự tạo file `.import` và `.uid`. Godot tự sinh khi import (chạy headless `--import`).

## 4. Các cách đã cân nhắc

| Cách | Được | Mất |
|---|---|---|
| **1. Sửa tool dựng hang rồi chạy lại** ✅ | Tool vẫn là bản gốc của hang, chạy lại lúc nào cũng ra đúng | Ghi đè toàn bộ scene hang, cửa hang và mesh; diff `.tscn` lớn |
| 2. Sửa thẳng `ritual_keeper_cave.tscn` | Diff gọn | Tool lệch với scene, chạy lại tool thì 4 bệ đá quay về |
| 3. Chỉ viết script, người dùng tự dựng trong Editor | Đúng `CONSTRAINTS.md` nhất | Người dùng phải làm phần lớn việc tay |

Người dùng chọn **cách 1**.

Panel đặt trong HUD và mở qua EventBus, theo đúng mẫu shop (`EventBus.shop_opened` → `ShopBinder` → `TWFShopUI`) để thống nhất cách khóa điều khiển và ẩn HUD (Claude quyết định).

## 5. Thiết kế

### 5.1 Trong hang (Khoang 2, cửa ở z = −15.6, rộng 4.4 m)

**Gỡ bỏ** (trong tool và scene):
- `Pedestal_0` đến `Pedestal_3`.
- `ReliefCarvingSprite`, `ReliefPromptPoint`, `ReliefInteractable`.
- Các hàm sinh mesh bệ đá, texture 4 biểu tượng và texture phù điêu.

Khối đá bia (nằm trong mesh props) và `ReliefSteleCollider` **giữ lại** làm trang trí.

**Thêm** vào dưới `AncientDoorPuzzle`, mặt quay về +Z (hướng người chơi), ngang tầm mắt:

| Node | Vị trí gần đúng | Thành phần |
|---|---|---|
| `OriginalPictureFrame` | (≈−4.1, 1.75, chân vách theo SDF) | khung đá + mặt tranh hiện ảnh đầy đủ + `Interactable` "Xem bức tranh cổ" + `PromptPoint` + đèn nhỏ |
| `PuzzlePictureFrame` | (≈+4.1, 1.75, chân vách theo SDF) | khung đá + mặt tranh hiện thứ tự mảnh hiện tại + `Interactable` "Ghép bức tranh" + `PromptPoint` + đèn nhỏ |

- Mặt tranh rộng khoảng 1.1 m, cao khoảng 1.13 m (giữ tỉ lệ 582:600), viền khung đá dày khoảng 0.12 m. Mesh khung sinh trong tool bằng `_add_beveled_stone` với vật liệu đá chạm có sẵn, lưu vào `assets/meshes/ritual_cave/cave_picture_frame.tres`. Hai khung dùng chung mesh.
- Builder tự tìm chân vách theo SDF từ (±4.1, −12) đi về phía Bắc, rồi xoay mặt tranh theo pháp tuyến vách (vách Khoang 2 cong nên hai khung hơi chếch vào giữa phòng). Không đặt ở ±3.4 vì sẽ đè lên trụ vòm cửa (mép ngoài x = 3.03).
- Dời `Target_06B_Puzzle` (dấu mục tiêu trên minimap) sang khung bên phải.
- Không cần collider riêng cho khung vì vách đã có collider.

### 5.2 Mặt tranh trên vách: shader `assets/shaders/world/picture_slide_tiles.gdshader`

- Shader spatial, đọc `picture: sampler2D`, `cell_tile[9]: int` (mảnh nào đang nằm ở ô nào, −1 là ô trống), `grid_size`, `empty_color`, `gap_color`, `glow`.
- Mỗi điểm ảnh tính ra ô đang chứa nó, rồi lấy đúng phần ảnh của mảnh nằm ở ô đó. Ô trống tô màu đá tối. Giữa các mảnh có đường kẻ mảnh màu tối.
- Khung trái dùng cùng shader với thứ tự đã giải và không có ô trống. Khung phải được controller cập nhật `cell_tile` mỗi lần trượt mảnh, và tăng `glow` khi giải xong.
- Mỗi khung cần một material riêng (`resource_local_to_scene` hoặc `duplicate()`), vì không dùng instance uniform cho mảng được.

### 5.3 Logic bàn cờ: `SlidingPuzzleBoard` (`RefCounted`, thuần logic)

- `grid_size` mặc định là 3. `cells: Array[int]`, trong đó `cells[i]` là id mảnh ở ô `i` và −1 là ô trống. Lúc đã giải, ô `i` chứa mảnh `i`, riêng ô cuối (dưới phải) là ô trống.
- API: `can_move(cell)`, `move(cell) -> bool` (chỉ trượt được mảnh nằm sát cạnh ô trống), `move_toward_empty(dir: Vector2i) -> bool`, `is_solved()`, `apply_moves(seq)`.
- Signal `changed`, `solved`.
- **Thứ tự xáo cố định** sinh bằng cách áp một chuỗi bước trượt cố định lên trạng thái đã giải, nên chắc chắn giải được. Chuỗi 8 bước, không bước nào đi ngược bước ngay trước nó, và kết quả không được là trạng thái đã giải. Để người chơi mở cửa nhanh, hàng trên cùng của tranh giữ nguyên làm mốc, chỉ 5 mảnh ở hai hàng dưới bị xáo, và lời giải ngắn nhất là 8 bước (test giữ trong khoảng 6–8). Chuỗi lưu dạng `const` trong controller.

### 5.4 Panel ghép tranh: `ui/scenes/hud/sliding_puzzle.tscn` + `ui/scripts/sliding_puzzle_ui.gd`

- Nền tối mờ phủ toàn màn hình, ở giữa là bàn 3×3 khoảng 730×750 px trên khung thiết kế 1920×1080, góc trên phải có nút đóng ✕. **Ngoài ra không có gì khác.**
- Mỗi mảnh hiện một phần ảnh (AtlasTexture, vùng 194×200). Ô trống để tối.
- Điều khiển:
  - Bấm chuột vào mảnh nằm sát ô trống thì mảnh trượt sang ô trống (tween khoảng 0.12 s).
  - Các action `up`, `down`, `left`, `right` có sẵn (WASD, mũi tên, D-pad nếu đã map) đẩy mảnh vào ô trống. Ví dụ bấm `left` thì mảnh nằm bên phải ô trống trượt sang trái.
  - Bấm phím trong lúc mảnh đang trượt thì kết thúc ngay tween cũ rồi mới thực hiện bước mới.
- Esc (`ui_cancel`), nút ✕ hoặc phím `interact` đều đóng panel. Thứ tự các mảnh vẫn giữ trong controller.
- Khi panel đang mở thì chặn mọi phím (`set_input_as_handled`). Chặn mở Sổ, Bản đồ và dùng vật phẩm nhanh giống cách `hud_binder.gd` đang chặn khi mở shop.
- Khi giải xong:
  1. Khóa thao tác.
  2. Mảnh cuối hiện dần vào ô trống (khoảng 0.35 s).
  3. Cả bàn sáng lên (khoảng 0.8 s).
  4. Panel tự đóng.
  5. Controller mở cửa.

### 5.5 Panel xem tranh gốc: `ui/scenes/hud/picture_viewer.tscn` + `ui/scripts/picture_viewer_ui.gd`

- Nền tối mờ, ở giữa là ảnh cỡ lớn (cao khoảng 800 px) có viền khung, góc trên phải có nút ✕. Không có chữ.
- Esc, nút ✕ hoặc `interact` đều đóng panel. Panel cũng chặn mọi phím như panel ghép tranh.

### 5.6 Kết nối

- EventBus (`scripts/auto_load/event/event_bus.gd`) thêm:
  - `picture_view_requested(texture: Texture2D)`
  - `sliding_puzzle_requested(board: SlidingPuzzleBoard, texture: Texture2D)`
  - `picture_panel_closed()`
- `PicturePanelBinder` (Node trong HUD, theo mẫu `ShopBinder`):
  - Khi nhận yêu cầu mở panel:
    1. Đóng Sổ và Bản đồ nếu đang mở.
    2. `player.set_controls_enabled(false)`.
    3. Ẩn gợi ý tương tác.
    4. `CutsceneDirector.hold_world`.
    5. `CutsceneDirector.protect_player`.
    6. `hud.set_gameplay_hud_hidden(true)`.
    7. Mở panel tương ứng.
  - Khi panel đóng thì làm ngược lại rồi phát `picture_panel_closed`.
  - Có `is_open()` để `hud_binder.gd` dùng làm điều kiện chặn, giống `shop_binder.is_shop_open()`.
- Panel thao tác trực tiếp trên `SlidingPuzzleBoard` mà controller đưa sang.
- `CaveDoorPuzzleController` (viết lại `scripts/objects/ritual_cave/cave_door_puzzle_controller.gd`, giữ `class_name` và signal `door_opened`):
  - Export:
    - `picture_texture: Texture2D`
    - `original_interactable: Interactable`
    - `puzzle_interactable: Interactable`
    - `puzzle_picture_mesh: MeshInstance3D`
    - `door_mesh`, `door_blocker`, `door_glow_light` (giữ nguyên các export này)
  - Bỏ hai export `pedestals` và `relief_interactable`.
  - Lúc `_ready`, tạo board theo thứ tự xáo cố định, rồi nối `board.changed` để cập nhật shader khung phải.
  - Khi board phát `solved` và sau đó nhận `picture_panel_closed`, gọi `_open_door_animated()` như hiện nay, khóa `puzzle_interactable`, và đặt khung phải về trạng thái đã giải và đang sáng.
  - Nếu cờ đã bật sẵn (load save), `_apply_opened_immediate()` đặt khung phải về trạng thái đã giải, khóa tương tác, cửa mở sẵn.

### 5.7 Ảnh

Chép ảnh người dùng gửi vào `assets/sprites/ritual_cave/moc_huou_picture.png`, để Godot tự import (texture lọc mượt, có mipmap cho mặt tranh 3D).

### 5.8 Lời thoại và mô tả quest

| File | Nội dung mới (bản nháp) |
|---|---|
| `dialog/timelines/ritual_keeper_06a_complete.dtl` dòng 8 | "Muốn mở cửa, ngươi phải ghép lại [b][color=#1B5E3A]bức tranh Mộc Hươu[/color][/b] trên vách cạnh cửa. Bức tranh gốc treo bên trái, hãy nhìn kỹ rồi xếp lại các mảnh ở bức bên phải. Hãy vào trong mở cửa trước đi, cửa vừa thông lão sẽ vào theo ngay!" |
| `dialog/timelines/ritual_keeper_06b_hint.dtl` dòng 3 | "Hai bên cánh cửa cổ có hai bức tranh: bên trái là [b][color=#1B5E3A]tranh gốc Mộc Hươu[/color][/b], bên phải là bức đã bị xáo trộn. Ghép bức bên phải cho giống bức gốc là cửa sẽ mở. Mở cửa xong nhớ lấy [b][color=#1B5E3A]Nước Thần[/color][/b] từ Giếng Thiêng nhé!" |
| `resources/quests/moc/mq_moc_06b.tres` `description` | "Ghép lại bức tranh Mộc Hươu cạnh cánh cửa cổ để mở cửa" |
| `resources/quests/moc/mq_moc_06b.tres` `summary` | "…cần lấy Nước Thần ở giếng cổ sâu trong hang. Hãy xem bức tranh gốc bên trái cánh cửa đá cổ, rồi ghép lại bức tranh bị xáo trộn bên phải để mở cửa và lấy Nước Thần." |
| `docs/Quest_Design.md` mục MQ-MOC-06B và các dòng 845, 975 | Viết lại theo câu đố ghép tranh |

### 5.9 File cũ không còn dùng

Không còn dùng sau thay đổi này:
- `scripts/objects/ritual_cave/cave_puzzle_pedestal.gd` và file `.uid` của nó
- `assets/meshes/ritual_cave/cave_puzzle_pedestal.tres`
- `tex_sym_seed.tres`, `tex_sym_sprout.tres`, `tex_sym_sapling.tres`, `tex_sym_tree.tres`
- `tex_relief_growth.tres`

**Chỉ xóa khi người dùng đồng ý** (theo `CONSTRAINTS.md` §6).

### 5.10 Dựng lại hình ảnh hang (người dùng yêu cầu thêm, đã duyệt hướng)

**Lỗi hiển thị hiện tại** (thấy qua ảnh chụp trong Godot theo góc camera game)
- Vách được dựng như tấm địa hình trên lưới 1.25 m nhưng chỉ làm một dải mỏng quanh mép (`_build_cave_floor_and_walls`). Hệ quả:
  - Mép ngoài thành hình bậc thang.
  - Lộ các ô đen kiểu bàn cờ.
  - Có mảnh tam giác lơ lửng.
  - Vách vọt lên 8.6 m chỉ trong khoảng 1.85 m, nên mặt đá bị kéo thành mảnh nhọn.
- Vách quá cao so với camera nhìn xuống 30°, lòng hang bị bóp thành con hẻm.
- Sàn ở cửa hang dừng đột ngột thành một đường thẳng, phía sau là khoảng đen.
- Vũng nước ở Khoang 1 trông như cái đĩa trên cột.
- Cả hang chung một tông xanh lục. Rễ cây là que nâu thẳng. Cột sáng trên giếng là một tấm phẳng.

**Giữ nguyên** (để gameplay không đổi)
- SDF bố cục 3 khoang (`_eval_cave_sdf`).
- Mọi điểm xuất hiện, NPC marker, dấu nhiệm vụ, giếng, cửa đá, cổng ra, đồ ẩn cư.
- **Collider sàn và vách** vẫn sinh như cũ, theo lưới 1.25 m và cùng ngưỡng.
- Cảnh cửa hang bên ngoài (`ritual_cave_entrance.tscn`) không đổi.

**Hình ảnh mới: "hang của Mộc Hươu"**, lấy cảm hứng từ bức tranh
- **Vách và sàn:**
  - Dựng thành một tấm địa hình liền trên lưới mịn (khoảng 0.5 m), phủ kín toàn vùng nhìn thấy (khoảng x ±22, z −40..+27). Không còn ô thủng hay mép bậc thang.
  - Vách cao khoảng 4–5 m, dốc lên trong khoảng 2–3 m, mép đá lởm chởm nhờ nhiễu.
  - Đỉnh vách phủ rêu, xa dần thì tối dần vào bóng đen.
  - Sàn ở cửa hang mờ dần vào bóng tối.
  - Mesh vách và sàn chia thành vài khúc theo trục z, để mỗi khúc chỉ nhận đèn gần nó (GL Compatibility giới hạn 8 đèn cho mỗi object).
- **Bảng màu:**
  - Đá xám xanh sẫm.
  - Rêu ở chân và đỉnh vách.
  - Khoang 1 ấm màu lửa trại.
  - Khoang 2 trung tính, đèn nhấn rọi 2 bức tranh.
  - Khoang 3 xanh ngọc.
  - Ambient tối và lạnh hơn để tăng tương phản.
- **Chi tiết:**
  - Dây leo phát sáng xanh ngọc, ánh sáng nhịp nhẹ (shader riêng), bò dọc vách và quấn quanh khung cửa.
  - Rễ cây lớn xoắn vắt qua đỉnh vách rồi thõng xuống.
  - Cụm nấm phát sáng và tinh thể nhỏ ở chân vách.
  - Đom đóm và bào tử bay trong mỗi khoang.
  - Cột sáng mềm có bụi sáng ở Khoang 3.
  - Cánh cửa khắc họa tiết gạc hươu thay cho hình thoi.
  - Lối đá dẫn tới cửa.
  - Vũng nước phẳng, dùng vật liệu nước.

## 6. Kiểm tra

- `scripts/tests/sliding_puzzle_board_check.gd` (chạy `godot --headless -s`) kiểm tra:
  - Không trượt được mảnh nằm xa ô trống.
  - `move_toward_empty` đẩy đúng hướng.
  - Thứ tự xáo cố định khác trạng thái đã giải.
  - Áp ngược chuỗi bước xáo thì về trạng thái đã giải.
  - `solved` chỉ phát một lần.
- Chạy tool dựng hang ở chế độ headless, mở lại scene hang để kiểm tra:
  - Không còn `Pedestal_*`.
  - Có 2 khung tranh và các export đã được gán.
  - Không có lỗi parse.
- Chụp hang trong Godot theo góc camera game (fov 25, offset (0, 21.21, 36.74)) tại 6 điểm cùng một ảnh tổng quan, so trước và sau, rồi gửi người dùng xem.
- Các phần cần người dùng chơi thử trong game: vị trí và độ sáng 2 khung tranh, cảm giác trượt mảnh, chặn phím, cửa mở, load lại save.

## 7. Việc để builder tự quyết

- Kích thước và màu chính xác của panel (theo theme UI sẵn có trong `ui/theme`), font của nút ✕.
- Màu và cường độ đèn khung tranh, độ sáng mặt tranh trên vách để không bị cháy dưới `PuzzleHallLight`.
- Chuỗi 8 bước xáo cụ thể.
- Tên các file và node phụ không nêu ở trên.
