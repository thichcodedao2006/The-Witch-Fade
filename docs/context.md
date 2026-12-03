# Context – Phiên làm việc The Witch Fade (03/12/2026, phiên 4: Skill HOA-01 Phóng Hỏa)

## Quy tắc làm việc (CLAUDE.md)
- Luôn trả lời bằng tiếng Việt.
- **Không tự sửa/tạo/xóa file** khi chưa được yêu cầu. Mặc định chỉ đọc, đưa code mẫu kèm vị trí file để người dùng tự áp dụng. Code `.gd` người dùng tự sửa.
- Editor-first: scene, node, `.tres` chỉnh trong Editor; code chỉ lo logic. Bỏ qua `.godot/`.
- Quy trình VFX: **làm preview trước → người dùng duyệt → mới thêm file vào project**.
- **Bài học phiên này**:
  - Trước khi ghi file phải `ls` thư mục đích. Lần này mình đã lỡ ghi đè `HOA-01_frames.tres` có sẵn, sau đó đã khôi phục từ git.
  - Không chạy `git status` không có `timeout`: lệnh bị treo sẽ để lại `.git/index.lock`.
  - Giữ nguyên uid Godot đã gán. Uid tự sinh có thể bị Godot thay.
  - `device_commit_files` có thể ghi lại bản đệm cũ nếu dùng lại cùng `stagedPath`. Mỗi lần ghi đè nên dùng thư mục outputs mới, rồi kiểm tra lại md5 hoặc so pixel.
- Preview VFX: artifact **"Preview Phóng Hỏa HOA-01"** (https://claude.ai/artifact/DaEvs8Ykh6SAbhKZ2tEQLz). Có sân tập: nón ngắm, WASD đi chậm, khóa hướng, Space ngắt, nút so bản mới/cũ, dải frame.

---

## 1. Thông số HOA-01 (theo `docs/Refactor_Skill.docx.md`, đã chỉnh theo yêu cầu người dùng)
| | LV1 | LV2 |
|---|---|---|
| Nón | 90°, tầm hiện **4 m** (đề xuất đổi 4,5 m cho khớp hình) | giữ |
| Thời gian | 5 s | 5 s |
| Nhịp | 10 × 16 (0,5 s/nhịp) | 12 × 18 |
| Cháy | +1 stack/nhịp | giữ |
| Mana / CD | 30 / 5 s (đề xuất, tài liệu chưa ghi). CD tính từ lúc lửa tắt | |

- `Moc_Skill.md` ghi thông số cũ (1,5 s / 6 nhịp), **không dùng**.
- Chỉ nhịp đầu `can_trigger_reaction = true`, các nhịp sau `false`.

### Cơ chế đã chốt (cuối phiên)
- **AIM_RELEASE**: giữ phím hiện nón ngắm (`area_shape = CONE`), thả phím để phun.
- Phun 5 s, **đi chậm 50%** (StatsComponent MULTIPLY 0.5, source `HOA-01_slow`).
- **Hướng phun và hướng mặt khóa** tới khi xong: đi ngược lại cũng không quay mặt.
- Ngắt khi: dùng skill khác, đánh thường, lướt, chết, bị khóa điều khiển (hội thoại/cutscene). Bị đánh (Hurt) **không** ngắt.
- Các phương án đã thử rồi bỏ:
  - Phun theo chuột liên tục.
  - Đứng im hoàn toàn bằng state Cast.

---

## 2. File trong project
### Người dùng đã tạo theo hướng dẫn (đã thấy trong project)
- `scripts/skills/data/channel/flamethrower_skill_data.gd` (`FlamethrowerSkillData`)
- `scenes/skills/player/hoa/skills/flamethrower_skill.gd` + `.tscn` (`FlamethrowerSkill`)
- `scenes/skills/player/hoa/instances/flamethrower.gd` (`Flamethrower: SkillEntity`)
- `skill_data.gd`: enum `AreaShape { NONE, CIRCLE, LINE, CONE }` (CONE thêm ở cuối)
- `skill_aim_indicator.gd`: nón `_cone` tạo bằng code (ArrayMesh hình quạt, mượn material `Line/Fill`, cull disabled). `area_size` x = tầm, y = góc.

### Claude đã tạo/ghi vào project
| File | Nội dung |
|---|---|
| `scenes/skills/player/hoa/instances/flamethrower.tscn` | `Flamethrower` (Node3D, script) → `Visual` → `Flame` (AnimatedSprite3D, nearest, alpha_cut Discard, billboard tắt, pixel_size 0.03125). Export `visual`, `flame` đã gán. |
| `resources/skills/hoa/flamethrower_skill.tres` (uid `csxail0ss1tnx`) | HOA-01 "Phóng Hỏa", HOA, ATTACK, power [16,18], mana [30,30], cd [5,5], tick [10,12], burn `burn.tres` 1/nhịp, area_shape CONE, area_size [(4,90),(4,90)], icon = frame trên `HOA-01_sheet.png`, scene = `flamethrower_skill.tscn` |
| `assets/vfx/hoa/HOA-01/HOA-01_stream_sheet.png` (1380×328, uid `xqqsgsqb3wx4`) | **Bản v4 cột lửa đã duyệt.** Frame 168×104, lề 4, bước 172: `start` 4 (y=4), `loop` 8 (y=112), `end` 6 (y=220). Miệng phun ở pixel (3, 52). |
| `HOA-01_stream_sheet.png.import` | Lossless, Detect 3D tắt |
| `HOA-01_stream_frames.tres` (SpriteFrames, uid `c1qlcavpaba7i`) | `start` / `loop` (lặp) / `end`, 20 fps |

- `HOA-01_frames.tres` + `HOA-01_sheet.png` có sẵn (112×56, có anim `hit`): **không đổi**. Godot tự lưu lại thêm uid `3frffi63r5kp`. Anim `hit` dùng được cho hiệu ứng trúng đòn.
- Asset cũ `assets/vfx/hoa/flamethrower/` (96×40): không dùng.
- Script sinh sheet nằm ở workspace cloud: `gen_flame4.py`. Đây là nhiễu giá trị tuần hoàn theo X, trôi theo dòng chảy `FLOW = 2W / chu kỳ`, nên loop liền. Gồm:
  - Viền tối 1 px.
  - Lưỡi lửa: 2 nhóm, có thêm nhóm dày ở nửa đầu cột.
  - Mảnh lửa và tàn lửa 2×2.

### Thiết kế sprite (đã duyệt v4)
- Cột lửa liền khối, lõi trắng vàng ở miệng, vân lửa chảy dọc, loe tới khoảng 1,9 m, dài khoảng 4,6 m.
- Mép có lưỡi lửa nhọn (mọc lên rồi tắt khi trôi), đầu cột rách, có mảnh lửa và tàn lửa.
- Nét kiểu HOA-00: dải màu gọn, không có pixel lẻ, viền (48,10,12).
- Các bản đã bỏ:
  - v1: hạt rời, 14 fps.
  - v2: hạt rộng hơn.
  - v3: hạt có viền, nhưng nhìn rời rạc từng cục.

---

## 3. Code đã đưa (tóm tắt, chưa xác nhận đã áp dụng hết)
### `skill_caster.gd`
- `start_cooldown(id, seconds)`: đặt hồi chiêu tính từ bây giờ.
- `peek_aim(data)`: giờ không còn dùng, có thể xóa.

### `flamethrower_skill_data.gd` (bản cuối)
- Các export: `duration` 5, `tick_count` [10,12], `burn_status`, `burn_per_tick` 1, `move_speed_mult` 0.5.
- `get_tick_count()`.
- `get_cone_range()` = `area_size.x`, `get_cone_angle()` = `area_size.y`. Đã bỏ `cone_angle` / `cone_range`.
- Lỗi `get_cone_angle` không tồn tại: do người dùng còn file bản cũ. Đã đưa lại file đầy đủ.

### `flamethrower_skill.gd` (bản cuối: đi chậm + khóa hướng)
- `roots_caster()` = false, `get_cast_anim()` = "".
- `get_cooldown_delay()` = duration, để không dùng lại được trong lúc phun. Khi lửa tắt gọi `start_cooldown(cd)`.
- `_execute`: tạo entity qua `spawn_entity(..., _configure_stream.bind(d, level))`, rồi:
  - Khóa hướng mặt: `facing_locked = true`.
  - Thêm modifier làm chậm.
  - Chạy `channel_anim` phủ (tùy chọn).
- Ngắt (`_ready` nối tín hiệu):
  - `SkillCaster.skill_cast` (skill khác, gọi `stop_channel(false)`).
  - `Dash.dash_started`.
  - `HealthComponent.died`.
  - `_physics_process`: khi `input_enabled` = false.
- `_on_stream_ended` (gọi 1 lần, nối cả `finished` và `tree_exiting`): mở khóa hướng, gỡ làm chậm, xóa anim phủ, `start_cooldown`.

### `player.gd`
- `var facing_locked := false`.
- `face_input()` return sớm nếu `is_overlay_active() or facing_locked`.

### `flamethrower.gd` (entity)
- Signal `finished`.
- Số liệu gán trước `add_child`: `tick_count`, `tick_interval` = duration / tick, `power`, `reach`, `half_angle`, `burn_list`.
- Nhịp đầu đánh ngay. Mỗi nhịp:
  - `AreaBlast.find_targets` (cầu bán kính `reach`).
  - Lọc theo góc nón (mục tiêu sát người dưới 0,6 m luôn trúng).
  - Tạo `DamagePacket`.
- Hình: `Orient.face_along_ground(visual, origin, aim_dir, toward_camera)`. Anim `start` → `loop` → `stop()` → `end` → `queue_free`.
- **Điểm cast ở tay (đã đưa code, chưa xác nhận)**:
  - `cast_point` (skill gán từ `data.cast_point`).
  - `_hand = caster.get_cast_origin(cast_point, aim_dir) - caster.global_position`, tính 1 lần trong `_ready`.
  - `_update_pose`: `origin = caster.global_position + _hand`.
  - Truy vấn sát thương ở độ cao `_hand.y`.
  - Bỏ `height` / `forward_offset`, `toward_camera` 0.5 → 0.25.

---

## Việc tồn đọng
1. **Trong Editor:**
   - `flamethrower.tscn` → `Visual/Flame`: Sprite Frames = `HOA-01_stream_frames.tres`, **Offset = (81, 0)**, Pixel Size 0.03125.
   - `flamethrower_skill.tscn`: gán **Stream Scene** = `flamethrower.tscn` (nếu chưa).
   - `flamethrower_skill.tres`: **Area Size = [(4.5, 90), (4.5, 90)]**, Cast Mode AIM_RELEASE, Cast Point = `FlameCastPoint`, Move Speed Mult 0.5. Lưu lại để Godot bỏ các thuộc tính cũ.
   - `player.tscn`: thêm Marker3D **`FlameCastPoint`** dưới `Direction`, đặt ở tay (gợi ý (0, 0.6, 0.35)). Không dùng chung `CastPoint` (đang ở z = 1,44 m).
   - Gắn HOA-01 để test: `SkillInventory.starting_skills` thêm HOA-01 rồi equip, hoặc `SkillCaster.default_loadout`. Save cũ có thể ghi đè loadout.
2. **Áp dụng + test code:** facing lock trong `player.gd`, `flamethrower_skill.gd` bản cuối, điểm cast ở tay trong `flamethrower.gd`, data script bản cuối. Báo lỗi compile nếu có.
3. **Tùy chọn:**
   - Anim nhân vật lặp khi phun (`channel_anim`). Không có thì đi lùi sẽ trượt anim walk.
   - Hiệu ứng trúng đòn (`hit_effect`, OneShotEffect dùng anim `hit` trong `HOA-01_frames.tres`).
   - Cập nhật `Refactor_Skill.docx.md` theo cơ chế mới (ngắm nón, khóa hướng, tầm 4,5 m, mana/CD).
4. **Từ phiên trước (chưa xác nhận):**
   - Hiệu ứng nổ mới HOA-00, `empower()`, trail dọc đất, hồi chiêu đòn gồng.
   - Kiểm tra import `HOA-00_projectile_sheet.png`.
   - Refactor StatusComponent, bug MQ-MOC-01, dọn print debug…

## Ghi chú kỹ thuật
- `SkillCaster._try_execute`: thứ tự `_face(dir)` → `execute()` → đặt cooldown (= cd + `get_cooldown_delay()`) → `cast_lock` → `skill_cast.emit`.
- Instance tạo trong `SkillCaster._ready` thì `@onready` của Player chưa chạy. Phải lấy node bằng `caster.get_node_or_null("Dash" / "HealthComponent")`.
- Overlay animation chỉ chạy ở idle/walk/sprint. `play_overlay_animation` đặt `_force_replay`, nên không gọi lại mỗi frame.
- `lock_movement` khiến `can_use_skills()` = false. State Cast `_exit` gọi `unlock_movement()`, dùng để phát hiện bị Hurt/Dead ngắt.
- `get_cast_origin(point, dir)` lấy marker dưới `Direction/`, chỉ dùng độ cao + khoảng cách tới trước, đặt theo `dir`.
- Godot 4.7, GL Compatibility. Sprite3D `offset.y` dương = dịch hình lên.
