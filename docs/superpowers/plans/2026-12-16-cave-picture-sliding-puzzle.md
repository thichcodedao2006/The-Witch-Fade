# Câu đố ghép tranh Mộc Hươu + dựng lại hang — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thay câu đố 4 bệ đá bằng ghép tranh trượt 3×3 (tranh gốc bên trái cửa, chỗ giải bên phải cửa), đồng thời dựng lại hình ảnh hang Người giữ lễ cho hết lỗi hiển thị và đẹp hơn.

**Architecture:**
- Logic bàn ghép nằm trong `SlidingPuzzleBoard` (RefCounted, thuần logic).
- Panel nằm trong HUD và mở qua EventBus, binder theo mẫu `ShopBinder`.
- `CaveDoorPuzzleController` giữ board và cập nhật shader mặt tranh trên vách.
- Scene hang do tool `tools/build_ritual_keeper_cave.gd` dựng lại, chạy headless.

**Tech Stack:** Godot 4.7.2 (GL Compatibility), GDScript, Godot shader language.

**Spec:** `docs/superpowers/specs/2026-12-16-cave-picture-sliding-puzzle-design.md`

**Godot:** `D:/Tools/Godot_v4.7.2-stable_win64_console.exe` (gọi tắt là `$GODOT` bên dưới)

## Global Constraints

- Không commit khi người dùng chưa review và chưa bảo commit (quy tắc của người dùng). Các bước "Commit" trong plan đổi thành "để nguyên trong working tree".
- Giữ nguyên tên node `AncientDoorPuzzle`, `class_name CaveDoorPuzzleController`, signal `door_opened`, cờ `moc.cave.door_opened`.
- Giữ nguyên SDF bố cục 3 khoang, mọi marker, spawn, cổng ra, và collider sàn/vách (lưới 1.25 m, cùng ngưỡng như hiện nay).
- Không tạo file `.uid` hay `.import` bằng tay. Godot tự sinh bằng lệnh `$GODOT --headless --path . --import`.
- Chữ hiển thị trong game viết bằng tiếng Việt. Panel ghép tranh chỉ có bàn 3×3 và nút ✕.
- Ảnh tranh: `assets/sprites/ritual_cave/moc_huou_picture.png` (582×600). Mỗi mảnh 194×200.

## Review Focus

1. **Bấm phím liên tục khi mảnh đang trượt:** vị trí hiển thị của các mảnh phải luôn khớp với board. Test ở Task 1 (board) và kiểm tra thủ công ở Task 3 (tween bị kết thúc trước khi thực hiện bước mới).
2. **Giải xong rồi bấm Esc ngay trong lúc tranh đang sáng:** cửa vẫn phải mở. Controller mở cửa dựa trên `board.solved` kết hợp `picture_panel_closed`, không phụ thuộc vào cách panel được đóng (Task 4).
3. **Load save đã mở cửa:** khung phải ở trạng thái đã giải và không tương tác được, khung trái vẫn xem được, cửa mở sẵn (Task 4).
4. **Esc khi panel đang mở không được bật menu Cài đặt.** Panel phải `add_to_group(&"esc_menu_blocker")` (Task 3).
5. **Phím tương tác đóng panel không được mở lại ngay.** Interactor tắt `unhandled_input` khi `set_controls_enabled(false)`, và panel phải gọi `set_input_as_handled()` (Task 3).

---

### Task 1: `SlidingPuzzleBoard` + self-check

**Files:**
- Create: `scripts/objects/puzzles/sliding_puzzle_board.gd`
- Test: `scripts/tests/sliding_puzzle_board_check.gd`

**Interfaces — Produces:**
- `class_name SlidingPuzzleBoard extends RefCounted`
- `signal changed`
- `signal solved`
- `var grid_size: int`
- `var cells: Array[int]`: `cells[i]` là id mảnh ở ô `i`, −1 là ô trống. Trạng thái đã giải: `cells[i] = i`, riêng ô cuối là −1.
- `func _init(size: int = 3)`: tạo board ở trạng thái đã giải.
- `func empty_cell() -> int`
- `func can_move(cell: int) -> bool`: true nếu ô đó nằm sát cạnh ô trống (4 hướng).
- `func move(cell: int) -> bool`: đổi chỗ mảnh với ô trống, phát `changed`. Nếu bước đó làm board được giải thì phát `solved`.
- `func move_toward_empty(dir: Vector2i) -> bool`: `dir` là hướng mảnh di chuyển, nên mảnh được chọn nằm ở `empty − dir`. Ví dụ `Vector2i.LEFT` chọn mảnh bên phải ô trống.
- `func apply_directions(dirs: Array[Vector2i]) -> void`: gọi `move_toward_empty` lần lượt, không phát `solved`.
- `func is_solved() -> bool`
- `func reset_solved() -> void`: về trạng thái đã giải, phát `changed`, không phát `solved`.

- [ ] **Step 1: Viết self-check** (`extends SceneTree`, chạy assert trong `_init()`, gọi `quit()` cuối hàm). Các assert:
  - board mới: `is_solved()`, `empty_cell() == 8`
  - `can_move(7) and can_move(5)`; `not can_move(0)`; `not can_move(4)`
  - `move(0) == false`, cells không đổi
  - `move_toward_empty(Vector2i.RIGHT)` trên board mới: mảnh 7 sang ô 8 nên `cells[8] == 7` và `cells[7] == -1`
  - `move_toward_empty(Vector2i.LEFT)` trên board mới trả `false` (không có mảnh bên phải ô cuối)
  - `CaveDoorPuzzleController.SCRAMBLE` (Task 4) áp lên board mới thì `not is_solved()`
  - áp `SCRAMBLE` rồi áp chuỗi đảo (đảo thứ tự, mỗi hướng nhân −1) thì `is_solved()` và `solved` phát đúng 1 lần
  - `apply_directions` không phát `solved`
  - `SCRAMBLE.size() == 24`; không có cặp liền kề nào là `d` rồi `−d`

- [ ] **Step 2: Chạy, xác nhận fail**
  - Lệnh: `$GODOT --headless --path . -s res://scripts/tests/sliding_puzzle_board_check.gd`
  - Kết quả mong đợi: lỗi parse "Identifier SlidingPuzzleBoard not declared".

- [ ] **Step 3: Cài đặt `sliding_puzzle_board.gd`** theo Interfaces.

- [ ] **Step 4: Chạy lại** (cần có `SCRAMBLE` của Task 4 thì phần assert scramble mới pass; Task 4 Step 1 thêm const này sớm). Mong đợi: thoát mã 0, không có dòng `Assertion failed`.

### Task 2: Shader mặt tranh + ảnh

**Files:**
- Create: `assets/shaders/world/picture_slide_tiles.gdshader`
- Create: `assets/sprites/ritual_cave/moc_huou_picture.png` (chép từ ảnh người dùng gửi)

**Interfaces — Produces** (uniform của shader):
- `picture: sampler2D` (source_color, filter_linear_mipmap)
- `cell_tile: int[9]`
- `grid_size: int = 3`
- `empty_color: vec4`
- `gap_color: vec4`
- `gap_width: float = 0.012`
- `brightness: float = 1.0`
- `glow: float = 0.0`

Cách vẽ:
- Shader spatial, `render_mode unshaded`.
- Mỗi fragment tính `cell = floor(UV*grid)`, `t = cell_tile[cell]`.
- Nếu `t < 0` thì tô `empty_color`. Ngược lại lấy mẫu `picture` tại `(vec2(t % grid, t / grid) + fract(UV*grid)) / grid`.
- Đường kẻ khe theo `gap_width`.
- `ALBEDO = color * brightness`, `EMISSION = color * glow`.

- [ ] **Step 1:** chép ảnh vào thư mục, chạy `$GODOT --headless --path . --import`. Mong đợi: sinh ra `moc_huou_picture.png.import`, không có lỗi.
- [ ] **Step 2:** viết shader. Kiểm tra bằng chính lần chạy tool ở Task 5 (không còn lỗi shader trong log). Ảnh chụp Khoang 2 phải hiện tranh.

### Task 3: EventBus + 2 panel + binder trong HUD

**Files:**
- Modify: `scripts/auto_load/event/event_bus.gd`. Thêm mục `# --- Picture puzzle ---`:
  - `signal picture_view_requested(texture: Texture2D)`
  - `signal sliding_puzzle_requested(board: SlidingPuzzleBoard, texture: Texture2D)`
  - `signal picture_panel_closed`
- Create: `ui/scripts/picture_viewer_ui.gd`. Interfaces:
  - `class_name TWFPictureViewerUI extends Control`
  - `signal close_requested`
  - `func open_panel(texture: Texture2D) -> void`
  - `func close_panel() -> void`
- Create: `ui/scripts/sliding_puzzle_ui.gd`. Interfaces:
  - `class_name TWFSlidingPuzzleUI extends Control`
  - `signal close_requested`
  - `func open_panel(board: SlidingPuzzleBoard, texture: Texture2D) -> void`
  - `func close_panel() -> void`
- Create: `ui/scenes/hud/picture_viewer.tscn`. Cấu trúc:
  - `Dim` (ColorRect đen alpha 0.72, mouse_filter STOP)
  - `Frame` (PanelContainer, StyleBoxTexture `BK_Popup_Panel.png`, căn giữa)
  - `Frame/Picture` (TextureRect, cao khoảng 800 px, `stretch_mode` keep aspect centered)
  - `CloseBtn` (Button "✕", `PaperButton`, 64×64, góc trên phải của Frame)
- Create: `ui/scenes/hud/sliding_puzzle.tscn`. Cấu trúc:
  - `Dim`
  - `Frame`, bên trong là `Board` (Control 738×761, tức tỉ lệ 1.27 của 582×600 cộng khe)
  - `Board/Tile0` đến `Board/Tile8` (TextureRect, mouse_filter PASS)
  - `CloseBtn`
- Create: `ui/scripts/picture_panel_binder.gd`. Interfaces:
  - `class_name PicturePanelBinder extends Node`
  - `@export var viewer_ui: TWFPictureViewerUI`
  - `@export var puzzle_ui: TWFSlidingPuzzleUI`
  - `@export var hud: TWFHud`
  - `func is_open() -> bool`
- Modify: `ui/scenes/hud/hud.tscn`. Thêm instance `Root/PictureViewer`, `Root/SlidingPuzzle` (cả hai `layout_mode = 1`, full rect) và node `PicturePanelBinder` có `node_paths`.
- Modify: `ui/scripts/hud.gd`. Thêm `@onready var picture_binder: PicturePanelBinder = get_node_or_null("PicturePanelBinder")`.
- Modify: `ui/scripts/hud_binder.gd`. Ở 4 chỗ đang chặn bằng `shop_binder.is_shop_open()` (book `can_open`, world_map `can_open`, toast vật phẩm, `_can_use_items`), thêm điều kiện `hud.picture_binder and hud.picture_binder.is_open()`.

**Hành vi:**
- **Binder khi mở panel:**
  1. Đóng Sổ và Bản đồ.
  2. `player.set_controls_enabled(false)`.
  3. `EventBus.interact_prompt_hidden.emit()`.
  4. `CutsceneDirector.hold_world(self)`.
  5. `CutsceneDirector.protect_player(self)`.
  6. `hud.set_gameplay_hud_hidden(true, 0.2)`.
  7. `open_panel`.
- **Binder khi panel phát `close_requested`:** gọi `close_panel`, hoàn tác 6 bước kia theo thứ tự ngược lại, rồi `EventBus.picture_panel_closed.emit()`.
- **Panel ghép tranh, phần hiển thị và điều khiển:**
  - Mỗi tile có `AtlasTexture` với region `(id%3*194, id/3*200, 194, 200)`. Ô trống thì ẩn tile của mảnh 8.
  - Click hoặc action `left`/`right`/`up`/`down` gọi board, rồi tween vị trí tile 0.12 s. Tween cũ được `kill()` và đặt ngay vị trí đích trước khi làm bước mới.
- **Panel ghép tranh, phần nhận và chặn phím:**
  - `ui_cancel`, `interact` và ✕ phát `close_requested`.
  - `_unhandled_input` nuốt mọi phím khi panel đang mở.
  - `_ready()` gọi `add_to_group(&"esc_menu_blocker")`.
- **Panel ghép tranh khi board phát `solved`:**
  1. Khóa thao tác.
  2. Tile 8 hiện dần 0.35 s.
  3. `Board.modulate` sáng lên rồi về lại (0.8 s).
  4. Tự phát `close_requested`.
- **Panel xem tranh:** chỉ đóng. Cũng nuốt phím và cũng vào nhóm `esc_menu_blocker`.

- [ ] **Step 1:** sửa EventBus. Viết 2 script panel và binder.
- [ ] **Step 2:** viết 2 file `.tscn` và sửa `hud.tscn`, `hud.gd`, `hud_binder.gd`.
- [ ] **Step 3:** kiểm tra parse.
  - Lệnh: `$GODOT --headless --path . --import`, sau đó chạy `scratchpad/check_hud.gd` (instantiate `hud.tscn` và assert `picture_binder.viewer_ui != null and puzzle_ui != null`).
  - Mong đợi: mã 0, không có `SCRIPT ERROR`.

### Task 4: Viết lại `CaveDoorPuzzleController`

**Files:**
- Modify: `scripts/objects/ritual_cave/cave_door_puzzle_controller.gd`

**Interfaces:**
- Consumes: Task 1 board; các signal EventBus ở Task 3; uniform `cell_tile`, `glow` của shader ở Task 2.
- Produces:
  - `const SCRAMBLE: Array[Vector2i]` gồm 24 bước, không có cặp liền kề đảo nhau, kết quả không phải trạng thái đã giải.
  - `@export var picture_texture: Texture2D`
  - `@export var original_interactable: Interactable`
  - `@export var puzzle_interactable: Interactable`
  - `@export var puzzle_picture_mesh: MeshInstance3D`
  - Giữ `door_opened_flag`, `door_drop_distance`, `door_open_duration`, `door_mesh`, `door_blocker`, `door_glow_light`.
  - Bỏ `pedestals` và `relief_interactable`.
  - `signal door_opened` không đổi.

**Hành vi:**
- **`_ready`:**
  - `assert` các export bắt buộc.
  - Tạo board, `apply_directions(SCRAMBLE)`.
  - Lấy material của mặt tranh: `get_surface_override_material(0)` hoặc `mesh.surface_get_material(0)`, rồi `duplicate()` và gán lại.
  - Nối `board.changed` tới `_push_tiles`.
  - Nối `original_interactable.interacted` để phát `picture_view_requested(picture_texture)`.
  - Nối `puzzle_interactable.interacted` để phát `sliding_puzzle_requested(board, picture_texture)`.
  - Nếu cờ đã bật thì gọi `_apply_opened_immediate()`.
- **Khi board `solved`:** đặt `_pending_open = true`.
- **Khi nhận `EventBus.picture_panel_closed`:** nếu `_pending_open` và cửa chưa mở thì gọi `_open_door_animated()`. Hàm này chạy như code hiện tại, cộng thêm:
  - `puzzle_interactable.enabled = false` và `hide_interact()`
  - tween `glow` của shader 0 → 1.2 → 0.35
- **`_apply_opened_immediate()`:**
  - `board.reset_solved()`
  - `puzzle_interactable.enabled = false`
  - đặt `glow` = 0.35
  - phần cửa giữ như code hiện tại
- **`_push_tiles()`:** `material.set_shader_parameter(&"cell_tile", PackedInt32Array(board.cells))`.

- [ ] **Step 1:** thêm `SCRAMBLE` trước để self-check ở Task 1 chạy được, rồi chạy Task 1 Step 4. Mong đợi: pass.
- [ ] **Step 2:** viết phần còn lại của controller.
- [ ] **Step 3:** chạy `$GODOT --headless --path . --import`. Mong đợi: không có lỗi parse controller.

### Task 5: Tool dựng hang — gỡ câu đố cũ, thêm 2 khung tranh, dựng lại hình ảnh

**Files:**
- Modify: `tools/build_ritual_keeper_cave.gd`

**Câu đố:**
- Bỏ:
  - `PEDESTAL_SCRIPT`
  - `_build_symbol_textures`, `_build_relief_texture`, `_draw_growth_icon`
  - `_build_pedestal_mesh`
  - các node bệ, phù điêu, relief prompt và interactable của bia
  - tham số `pedestal_mesh`, `sym_textures`, `relief_tex` của `_assemble_cave_scene`
- Thêm:
  - `const PICTURE_TEX_PATH`, `const TILE_SHADER_PATH`
  - `_build_picture_frame_mesh(mat_stone) -> ArrayMesh`: khung đá ngoài 1.34×1.37×0.16 m, lõi để trống cho mặt tranh. Lưu ra `cave_picture_frame.tres`.
  - `_add_picture_frame(parent, name, pos, frame_mesh, picture_mat, prompt, owner_root) -> Dictionary` trả về `{interactable, picture_mesh}`. Hàm này tạo:
    - `FrameMesh`
    - `Picture` (QuadMesh 1.1×1.134, cách 0.09 m về phía +Z)
    - `PromptPoint` (y + 1.0)
    - `Interactable` (đặt tại `Vector3(0, -1.25, 0.9)`, bán kính 1.5)
    - `FrameLight` (Omni ấm, energy 0.9, range 4.5, đặt trước tranh 1.2 m)
- Đặt khung trái tại x = −3.4 và khung phải tại x = +3.4; y = 1.75; z lấy theo điểm `_eval_cave_sdf(x, z) ≈ 0` gần z = −14.9, trừ đi 0.05 m.
- Material:
  - Mặt tranh phải: `ShaderMaterial` dùng `picture_slide_tiles`, `resource_local_to_scene = true`, khởi tạo `cell_tile` ở trạng thái đã giải (controller sẽ ghi đè).
  - Mặt tranh trái: cùng shader, một instance material khác, trạng thái đã giải và không có ô trống, tức `cell_tile = [0..8]`.
- Gán đủ 4 export mới cho `AncientDoorPuzzle`. Dời `Target_06B_Puzzle` sang `(3.4, 1.5, -14.6)`.

**Địa hình** (thay phần mesh của `_build_cave_floor_and_walls`):
- Tách phần collider thành `_build_cave_collision_faces() -> Dictionary`. Giữ nguyên thuật toán cũ ở lưới 1.25 m, chỉ bỏ phần phát mesh.
- `_build_cave_terrain_chunks(mat_floor, mat_walls) -> Array[Dictionary]`, mỗi phần tử là `{name, floor_mesh, walls_mesh}`:
  - Heightfield lưới `TERRAIN_STEP = 0.5`, x ∈ [−22, 22], z ∈ [−41, 27], phủ kín, không bỏ ô.
  - Chia 4 khúc theo z với các mốc [27, 3.5], [3.5, −5], [−5, −17.2], [−17.2, −41].
  - Tam giác có cả 3 đỉnh cao dưới 0.05 thì vào floor, còn lại vào walls.
- `_terrain_height(x, z, d) -> float`:
  - `d <= 0` thì cao 0.
  - Ngược lại `smoothstep(0, 2.6, d) * (WALL_TOP + crag)`, với `WALL_TOP = 4.4`, `crag` là nhiễu biên độ khoảng 0.5.
  - Cộng một lớp nhiễu nhỏ tần số cao trên sườn.
  - Ô cửa đá (|x| ≤ 2.4, z ∈ [−18.2, −15.0]) cao tới `DOOR_WALL_H = 5.9`, để khung vòm che kín.
- Màu vertex:
  - Đá: xám xanh sẫm `(0.30, 0.34, 0.37)` → `(0.44, 0.47, 0.48)`.
  - Rêu theo độ dốc và độ cao: `(0.25, 0.40, 0.22)` ở chân vách và trên đỉnh.
  - Đỉnh vách xa mép, ứng với `d > 3.5`, tối dần về `(0.03, 0.04, 0.04)` khi `d = 9`.
  - Sàn mờ dần về đen khi z từ 20.5 tới 26.5.
- `SubterraneanVoid` giữ nguyên.

**Trang trí** (mesh gộp mới, thêm vào `Environment`):
- `_build_glow_vines_mesh(mat_vine) -> ArrayMesh`:
  - Các ống mảnh (r 0.035–0.06), dùng lại `_emit_root_tube`.
  - Đường đi bám sườn vách: điểm đặt trên `d ≈ 0.4..1.6`, độ cao lấy theo `_terrain_height`, hơi nhô ra phía trong.
  - Khoảng 22 dây rải khắp 3 khoang, cộng 6 dây quấn quanh khung vòm cửa.
  - Màu vertex có alpha ngẫu nhiên, dùng làm pha nhịp sáng.
- `_build_roots_mesh(mat_bark) -> ArrayMesh`: thay danh sách `hanging_roots` thẳng bằng khoảng 12 rễ xoắn.
  - Bắt đầu trên đỉnh vách (`d ≈ 3`, y = 4.4), cong qua mép (`d ≈ 0.6`) rồi thõng xuống sàn.
  - Bezier bậc 3, có xoắn và rễ con.
  - Thêm 3 rễ lớn thõng xuống quanh giếng Khoang 3, không chắn trục z = 0.
- `_build_glow_flora_mesh(mat_glow) -> ArrayMesh`:
  - Khoảng 14 cụm nấm, mỗi cụm 3–5 cây (thân trụ cộng mũ bán cầu dẹt), mũ phát sáng xanh ngọc. Riêng Khoang 1 dùng màu vàng ấm.
  - Khoảng 10 cụm tinh thể (bát diện kéo dài) ở chân vách Khoang 3.
  - Tất cả đặt tại `d ∈ [-0.6, -0.15]`, tức sát chân vách phía trong.
- Vũng nước: bỏ khỏi floor, thay bằng một MeshInstance riêng `Puddle` (đĩa 10 cạnh, y = 0.02, dùng `_make_sacred_water_material()` với alpha 0.75, emission thấp).
- Cửa đá: trong `_build_ancient_door_mesh`, thay ô thoi ở giữa bằng huy hiệu tròn (`_add_octagonal_slab` mỏng) và 2 nhánh gạc hươu (ống đá `_emit_root_tube` màu đá sáng) ở mặt +Z.
- Shader mới `assets/shaders/world/cave_glow_vine.gdshader`: spatial, `unshaded`, `ALBEDO = base * COLOR.rgb`, `EMISSION = glow_color * (0.55 + 0.45 * sin(TIME * pulse_speed + COLOR.a * TAU)) * energy`. Dùng cho dây leo, mũ nấm và tinh thể.
- Ánh sáng và môi trường:
  - Ambient `(0.30, 0.36, 0.42)`, energy 0.55.
  - `glow_intensity` 0.55, `glow_bloom` 0.12.
  - `CavernRimLight` energy 0.32 và `shadow_enabled = false`, để bỏ bóng rễ kỳ dị trên sàn.
  - Bỏ `ReliefAccentLight`.
  - Lửa trại energy 3.6.
  - Thêm `WellTealUplight` tại `(0, 1.2, -24.4)` màu `(0.35, 1.0, 0.8)`.
- Cột sáng giếng: `_make_sunbeam_node` dùng `CylinderMesh` cùng một shader mờ dần theo chiều cao và theo cạnh (shader inline `Shader.new()` gán `code`), alpha tối đa 0.16.
- Hạt:
  - `FirefliesC1`, `FirefliesC2`, `SporesC3` dùng `_make_drift_particles(name, center, extents, color, amount)`: emission box, vận tốc 0.05–0.2, lifetime 6 giây.
  - `WellDustMotes` trong cột sáng.

- [ ] **Step 1:** sửa tool theo các mục ở trên.
- [ ] **Step 2:** chạy tool headless.
  - Lệnh: `$GODOT --headless --path . -s scratchpad/run_cave_tool.gd`
  - Mong đợi: in `BUILD DONE` và dòng thống kê tris, không có `SCRIPT ERROR`.
- [ ] **Step 3:** chạy `$GODOT --headless --path . --import`, sau đó chạy `scratchpad/check_cave_scene.gd`. Script này mở `ritual_keeper_cave.tscn` và assert:
  - không có node `Pedestal_*`
  - có `AncientDoorPuzzle/OriginalPictureFrame` và `PuzzlePictureFrame`
  - 4 export mới của controller khác null
  - `Collisions/FloorCollider` và `CavernWallCollider` có số mặt bằng với trước khi sửa (đếm trước bằng cùng script trên bản cũ)
- [ ] **Step 4:** chụp lại 7 ảnh.
  - Lệnh: `scratchpad/capture_cave.gd`, có đặt global `player_world_pos` theo điểm chụp.
  - So với `shots_before` để kiểm: không còn ô thủng hay mép bậc thang, cửa hang mờ dần, hai bức tranh hiện rõ, ánh sáng 3 khoang khác nhau.
  - Chỉnh rồi chụp lại cho tới khi đạt.

### Task 6: Lời thoại, mô tả quest, tài liệu quest

**Files:**
- Modify: `dialog/timelines/ritual_keeper_06a_complete.dtl` dòng 8, `dialog/timelines/ritual_keeper_06b_hint.dtl` dòng 3, `resources/quests/moc/mq_moc_06b.tres` (`description`, `summary`). Câu chữ lấy đúng mục 5.8 của spec.
- Modify: `docs/Quest_Design.md` mục MQ-MOC-06B (dòng 656–678) và các dòng 845, 975, viết lại theo câu đố ghép tranh.

- [ ] **Step 1:** sửa nội dung.
- [ ] **Step 2:** `grep -rn "bệ đá\|phù điêu" dialog resources docs/Quest_Design.md`. Mong đợi: không còn chỗ nào nói về câu đố cũ.

### Task 7: Xóa file cũ (người dùng đã đồng ý) và kiểm tra cuối

**Files — Delete:**
- `scripts/objects/ritual_cave/cave_puzzle_pedestal.gd` và `.gd.uid`
- `assets/meshes/ritual_cave/cave_puzzle_pedestal.tres`
- `tex_sym_seed.tres`, `tex_sym_sprout.tres`, `tex_sym_sapling.tres`, `tex_sym_tree.tres`
- `tex_relief_growth.tres`

- [ ] **Step 1:** `grep -rn` tên các file trên trong `*.gd`, `*.tscn`, `*.tres`. Mong đợi: không còn chỗ nào tham chiếu, ngoài `.godot/`.
- [ ] **Step 2:** `git rm` các file đó.
- [ ] **Step 3:** chạy lần lượt `--import`, self-check Task 1, `check_cave_scene.gd`, `check_hud.gd`. Mong đợi: tất cả pass.
- [ ] **Step 4:** gửi ảnh trước và sau cho người dùng, báo cáo theo format §9 của `CONSTRAINTS.md`, kèm các mục người dùng cần tự chơi thử.
