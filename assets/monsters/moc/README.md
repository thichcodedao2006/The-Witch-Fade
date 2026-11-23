# Quái map Mộc (`assets/monsters/wood`) — hướng dẫn cài đặt cho dev

Tất cả quái của khu **Mộc Thành** nằm trong `assets/monsters/wood/`. Mỗi con quái có một thư mục riêng. Phần hoạt ảnh làm giống `assets/characters/` (một spritesheet chung + một `AnimationLibrary`). Hiệu ứng skill của con nào thì để trong thư mục `vfx/` của con đó, định dạng giống `assets/vfx/moc/MOC-XX` và `assets/vfx/hoa/HOA-XX`.

Bản xem trước (sprite + thử skill trong trận): https://claude.ai/artifact/Q2D4LtVGmPyNqDfvLDttTs

## 1. Cấu trúc thư mục

```
assets/monsters/wood/
├── README.md
├── <quai>/
│   ├── spritesheets/   <ten>_spritesheet.png   (MỘT sheet chung chứa toàn bộ anim, 8 hướng)
│   │                   <ten>_spritesheet.json  (bố cục: frame bắt đầu của từng anim/hướng, số frame, fps, lặp)
│   ├── animations/     <ten>_animations.tres   (AnimationLibrary cho AnimationPlayer)
│   └── vfx/
│       └── <MA-SKILL>/ <MA>_sheet.png, <MA>_frames.tres, <MA>_particles.png, particle_0..3.png
```

Quái có nhiều giai đoạn/biến thể thì có nhiều cặp sheet + library trong cùng thư mục (ví dụ `wood_stag_phase1/2/3_*`).


## 2. Danh sách quái

| Thư mục | Tên | Khung | hframes × vframes | Chân chạm y | `offset` Sprite3D | Anim (mỗi anim × 8 hướng) | Ghi chú |
|---|---|---|---|---|---|---|---|
| `bee` | Ong rừng | 128×128 | 8 × 56 | 106 | `(0, 42)` | `idle`, `move`, `fly_high`, `strafe`, `dive`, `sting`, `hurt`, `death` | Quái thường, bay. Được Ong chúa triệu hồi (QBEE-03). |
| `queen_bee` | Ong chúa | 224×224 | 8 × 60 | 198 | `(0, 86)` | `idle`, `move`, `dash`, `spit`, `summon`, `enrage`, `hurt`, `death` | Boss phụ, 2 giai đoạn: `queen_bee` → `queen_bee_phase2` (cánh rách, giáp nứt). |
| `wood_stag` | Mộc Hươu | 320×320 | 16 × 38 | 290 | `(0, 130)` | `idle`, `walk`, `charge_windup`, `charge`, `antler_swipe`, `root_summon`, `shockwave`, `enrage`, `hurt`, `death` | Boss chính, 3 giai đoạn: `wood_stag_phase1/2/3` (lá trên gạc rụng dần, vết thương lộ tinh thể tím). |
| `wolf` | Sói rừng / Sói Rễ Cây | 128×128 | 8 × 60 | 118 | `(0, 54)` | `idle`, `walk`, `run`, `bite`, `retreat`, `howl`, `hurt`, `death` | 2 biến thể dùng chung thư mục: `wolf` (thường) và `wolf_corrupted` (Sói Rễ Cây). |
| `boar` | Lợn cây | 160×160 | 8 × 60 | 150 | `(0, 70)` | `idle`, `walk`, `idle_angry`, `charge_windup`, `charge`, `gore`, `hurt`, `death` | Trung lập cho đến khi bị đánh: `idle` → `idle_angry`. |
| `vine` | Dây leo ký sinh | 128×128 | 8 × 56 | 120 | `(0, 56)` | `hidden`, `emerge`, `idle`, `whip`, `bind`, `retract`, `hurt`, `death` | Đứng yên một chỗ, phục kích: `hidden` → `emerge`. |

Các giai đoạn/biến thể dùng chung khung, chân chạm và danh sách anim với bản gốc của nó.

### Thời lượng từng anim

| Quái | Anim: số frame @ fps (L = lặp) |
|---|---|
| Ong rừng | `idle` 4@12 L, `move` 6@14 L, `fly_high` 6@14 L, `strafe` 8@12 L, `dive` 8@14, `sting` 6@14, `hurt` 3@12, `death` 6@10 |
| Ong chúa | `idle` 6@8 L, `move` 6@10 L, `dash` 8@14, `spit` 8@12, `summon` 8@10, `enrage` 6@14 L, `hurt` 3@12, `death` 7@10 |
| Mộc Hươu | `idle` 6@8 L, `walk` 8@10 L, `charge_windup` 6@10, `charge` 6@14 L, `antler_swipe` 6@14, `root_summon` 8@10, `shockwave` 8@10, `enrage` 8@10, `hurt` 3@12, `death` 8@8 |
| Sói rừng / Sói Rễ Cây | `idle` 6@8 L, `walk` 8@10 L, `run` 6@14 L, `bite` 8@14, `retreat` 6@12, `howl` 6@8, `hurt` 3@12, `death` 6@8 |
| Lợn cây | `idle` 8@8 L, `walk` 8@10 L, `idle_angry` 6@10 L, `charge_windup` 6@10, `charge` 6@12 L, `gore` 8@12, `hurt` 4@12, `death` 8@12 |
| Dây leo ký sinh | `hidden` 6@6 L, `emerge` 6@12, `idle` 6@8 L, `whip` 8@14, `bind` 8@12, `retract` 4@10, `hurt` 3@12, `death` 6@8 |

## 3. Spritesheet và AnimationLibrary

Quy cách giống `assets/characters/README.md`:

- 8 hướng theo thứ tự `down, down_right, right, up_right, up, up_left, left, down_left`. Cả 8 hướng được vẽ riêng, không lật gương.
- Bố cục cụ thể nằm trong file `.json`: `animations.<anim>.start.<huong>` là chỉ số frame đầu tiên, `frame = start[huong] + k`. Ong, Sói, Lợn, Dây leo, Ong chúa có 8 cột. Mộc Hươu có 16 cột (khung 320 nên xếp 2 hướng trên một hàng). Không cần tự tính nếu dùng AnimationLibrary.
- Tên anim trong library: `action_direction`, ví dụ `walk_down_right`, `charge_left`, `antler_swipe_up`.
- Mỗi anim có 4 track discrete: `Sprite3D:texture`, `Sprite3D:hframes`, `Sprite3D:vframes`, `Sprite3D:frame`. Track trỏ tới node tên **`Sprite3D`** nằm ngay dưới root của AnimationPlayer.
- Anim lặp: `idle`, `walk`, `move`, `run`, `fly_high`, `strafe`, `charge`, `idle_angry`, `enrage` (ong chúa), `hidden`. Còn lại chạy một lần và phát `animation_finished`.

## 4. Cài quái vào map

### 4.1. Scene của quái

```
WoodStag (CharacterBody3D)          ← script AI của quái
├── CollisionShape3D
├── Sprite3D                        ← BẮT BUỘC đúng tên "Sprite3D"
├── AnimationPlayer                 ← Root Node = ".." (node quái)
├── VfxBack (Node3D)                ← chứa VFX vẽ SAU quái (aura_back)
└── VfxFront (Node3D)               ← chứa VFX vẽ TRƯỚC quái (aura_front, crystal_pulse...)
```

Thiết lập `Sprite3D`:

| Thuộc tính | Giá trị |
|---|---|
| `texture` | để trống cũng được (anim tự gán), hoặc gán sheet để thấy trong editor |
| `pixel_size` | **0.03125** cho mọi quái (cùng tỉ lệ với Witch, nên kích thước tương đối giữa các con đã đúng như bản xem trước) |
| `offset` | theo cột `offset` ở mục 2 (đưa chân về gốc node) |
| `billboard` | Enabled |
| `texture_filter` | Nearest |
| `shaded` | off |
| `alpha_cut` | Discard (thân quái là pixel art đặc, tránh lỗi sắp xếp độ sâu) |

### 4.2. Nạp AnimationLibrary

1. Chọn AnimationPlayer → tab Animation → **Animation → Manage Animations… → Load Library**.
2. Chọn `res://assets/monsters/wood/<quai>/animations/<ten>_animations.tres`.
3. Đặt tên library: dùng **tên rỗng** cho quái 1 giai đoạn. Quái nhiều giai đoạn thì nạp tất cả và đặt tên theo giai đoạn (mục 5).

```gdscript
$AnimationPlayer.play("walk_down_right")            # library tên rỗng
$AnimationPlayer.play("phase2/charge_left")         # library tên "phase2"
```

### 4.3. Chọn hướng theo camera

Hướng là hướng **trên màn hình**, nên tính theo camera chứ không theo trục thế giới:

```gdscript
const DIRS := ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]

static func dir_from_vector(v: Vector3, cam: Camera3D) -> String:
	var right := cam.global_transform.basis.x
	right.y = 0
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0
	var sx := v.dot(right.normalized())
	var sy := v.dot(fwd.normalized())
	if absf(sx) + absf(sy) < 0.001:
		return ""
	var a := atan2(sx, -sy)            # 0 = hướng về camera (down), PI/2 = right
	var idx := wrapi(int(round(a / (PI / 4.0))), 0, 8)
	return DIRS[idx]
```

### 4.4. Script hiển thị dùng chung (gợi ý)

Gắn vào node quái, hoặc tách thành node con `MonsterVisual`. Dán thêm `DIRS` và `dir_from_vector()` ở mục 4.3 vào cùng script:

```gdscript
extends Node3D
## Hiển thị quái Mộc: chọn anim theo hướng + giai đoạn.

@export var anim_player: AnimationPlayer
@export var phase_libs: Array[StringName] = [&""]   # ví dụ [&"phase1", &"phase2", &"phase3"]
var phase := 0
var facing := "down"
var action := "idle"

func face_toward(world_dir: Vector3) -> void:
	var d := dir_from_vector(world_dir, get_viewport().get_camera_3d())
	if d != "":
		facing = d

func play(new_action: String, restart := false) -> void:
	action = new_action
	var lib := phase_libs[phase]
	var key := ("%s/%s_%s" % [lib, action, facing]) if lib != &"" else ("%s_%s" % [action, facing])
	if restart or anim_player.current_animation != key:
		var pos := anim_player.current_animation_position
		anim_player.play(key)
		# đổi hướng giữa chừng anim lặp (walk/charge) thì giữ nguyên nhịp chân
		if not restart and anim_player.get_animation(key).loop_mode != Animation.LOOP_NONE:
			anim_player.seek(fmod(pos, anim_player.current_animation_length), true)

func play_once(new_action: String) -> void:
	play(new_action, true)
	await anim_player.animation_finished

func anim_length(a: String) -> float:
	var lib := phase_libs[phase]
	var key := ("%s/%s_%s" % [lib, a, facing]) if lib != &"" else ("%s_%s" % [a, facing])
	return anim_player.get_animation(key).length

func set_phase(p: int) -> void:
	phase = clampi(p, 0, phase_libs.size() - 1)
	play(action, true)

Trong mỗi frame của AI: tính hướng di chuyển/hướng tới mục tiêu → `face_toward(...)` → `play("walk")` hoặc `play("idle")`. Khi dùng skill: `await play_once("charge_windup")`, v.v. (xem kịch bản ở mục 7).

## 5. Giai đoạn và biến thể

| Quái | Library cần nạp (tên library gợi ý) | Khi nào đổi |
|---|---|---|
| Mộc Hươu | `wood_stag_phase1_animations.tres` (`phase1`), `..._phase2_...` (`phase2`), `..._phase3_...` (`phase3`) | Theo ngưỡng máu trong Enemy_Design (ví dụ 66% và 33%). Lúc đổi: phát VFX `STAG-05` (`crystal_pulse` + `leaf_fall`), anim `hurt`, rồi `set_phase(p)` và phát `enrage` |
| Ong chúa | `queen_bee_animations.tres` (`phase1`), `queen_bee_phase2_animations.tres` (`phase2`) | Khi vào giai đoạn 2 / cuồng nộ: `set_phase(1)` rồi chạy skill Cuồng nộ (`QBEE-04`) |
| Sói | `wolf_animations.tres` hoặc `wolf_corrupted_animations.tres` | Đây là 2 loại quái khác nhau (Sói rừng / Sói Rễ Cây), mỗi scene chỉ nạp 1 library, để tên rỗng |

`set_phase()` chỉ đổi library, nên frame/thời lượng anim giữa các giai đoạn khớp nhau và không bị giật.

## 6. VFX skill

### 6.1. File trong mỗi thư mục `vfx/<MA>/`

| File | Nội dung |
|---|---|
| `<MA>_sheet.png` | Spritesheet. Mỗi animation 1 hàng, lề 4 px, giữa các khung 4 px |
| `<MA>_frames.tres` | `SpriteFrames`: mỗi khung là 1 `AtlasTexture` cắt từ sheet, đã đặt sẵn tên anim, fps, loop |
| `<MA>_particles.png` | 4 hạt trên dải 68×16 |
| `particle_0.png` … `particle_3.png` | Hạt 12×12 cho `GPUParticles3D`/`CPUParticles3D`: 0 = hạt tròn, 1 = mảnh hình thoi (lá/gai), 2 = chớp sáng hình sao, 3 = mảnh vụn (vỏ cây/đất) hoặc bọt/khói |

### 6.2. Cài một hiệu ứng

1. Tạo `AnimatedSprite3D`, `Sprite Frames` = `res://assets/monsters/wood/<quai>/vfx/<MA>/<MA>_frames.tres`.
2. `billboard` = Enabled (hiệu ứng nằm trên mặt đất đã được vẽ sẵn phối cảnh elip, vẫn để billboard), `texture_filter` = Nearest, `shaded` = off, `alpha_cut` = Disabled.
3. `pixel_size` = **0.03125** (cùng tỉ lệ với quái). `offset` lấy ở bảng 6.4.
4. Phát:
   ```gdscript
   fx.play(&"impact")
   await fx.animation_finished   # chỉ có với anim không lặp
   fx.queue_free()
   ```
   Anim lặp (`telegraph`, `hold`, `aura_*`, `puddle_loop`...) tự dừng bằng code sau khoảng thời gian của skill.

Hàm tiện dụng:

```gdscript
func spawn_fx(frames: SpriteFrames, anim: StringName, pos: Vector3, offset: Vector2,
		parent: Node = null, duration := -1.0, flip := false, scale := 1.0) -> AnimatedSprite3D:
	var fx := AnimatedSprite3D.new()
	fx.sprite_frames = frames
	fx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fx.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fx.shaded = false
	fx.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	fx.pixel_size = 0.03125 * scale
	fx.offset = Vector2(-offset.x, offset.y) if flip else offset
	fx.flip_h = flip
	(parent if parent else get_tree().current_scene).add_child(fx)
	fx.global_position = pos
	fx.play(anim)
	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(fx.queue_free)
	elif not frames.get_animation_loop(anim):
		fx.animation_finished.connect(fx.queue_free)
	return fx
```

- **Theo quái/người chơi** (`follow`): truyền `parent` là node quái/người chơi (hoặc `VfxBack`/`VfxFront`), `pos` = vị trí của parent cộng độ cao.
- **Hiệu ứng có hướng** (`slash`, `streak`, `trail`, `dust`, `whip`, `telegraph` dạng làn...) được vẽ **hướng sang phải**. Nếu mục tiêu nằm bên trái màn hình thì `flip = true` (đảo cả `offset.x` như hàm trên). Bản xem trước còn xoay nhẹ theo nửa góc hướng; trong 3D có thể bỏ qua.
- **Thứ tự vẽ aura**: `aura_back` phải vẽ SAU quái, `aura_front` vẽ TRƯỚC quái. Đặt `sorting_offset = -1.0` cho `aura_back` và `+1.0` cho `aura_front` (hoặc `render_priority` -1 / +1). Có thể dùng `aura` (bản gộp) nếu không cần tách lớp.
- **Đổi mét**: mọi khoảng cách ở mục 7 tính bằng pixel của sprite; đổi sang mét = `px × 0.03125` (32 px = 1 m).

### 6.3. Danh sách skill

| Quái | Mã | Tên skill | Anim của VFX |
|---|---|---|---|
| Ong rừng | `BEE-00` | Cú đốt | `hit`, `dive_trail`, `venom` |
| Ong chúa | `QBEE-01` | Lao chích | `telegraph`, `streak`, `hit` |
| Ong chúa | `QBEE-02` | Phóng độc | `charge`, `projectile`, `splash`, `puddle_start`, `puddle_loop`, `puddle_end`, `poisoned` |
| Ong chúa | `QBEE-03` | Triệu hồi ong rừng | `call`, `spawn` |
| Ong chúa | `QBEE-04` | Cuồng nộ | `aura`, `aura_back`, `aura_front`, `burst` |
| Mộc Hươu | `STAG-00` | Quét gạc | `slash` |
| Mộc Hươu | `STAG-01` | Húc bằng sừng | `telegraph`, `dust`, `impact` |
| Mộc Hươu | `STAG-02` | Rễ cây trỗi dậy | `telegraph`, `rise`, `hold`, `retract`, `wall_rise`, `wall_hold`, `wall_retract`, `bind` |
| Mộc Hươu | `STAG-03` | Xung kích tha hóa | `charge`, `burst`, `scar` |
| Mộc Hươu | `STAG-04` | Cuồng nộ | `aura`, `aura_back`, `aura_front`, `roar` |
| Mộc Hươu | `STAG-05` | Chuyển giai đoạn (lá rụng, tinh thể) | `leaf_fall`, `crystal_pulse` |
| Sói rừng / Sói Rễ Cây | `WOLF-01` | Cắn liên tiếp | `bite`, `hit` |
| Sói rừng / Sói Rễ Cây | `WOLF-02` | Lao vồ / lùi ra | `dust` |
| Sói rừng / Sói Rễ Cây | `WOLF-03` | Hú gọi bầy | `howl` |
| Lợn cây | `BOAR-01` | Húc mạnh | `paw_dust`, `trail`, `impact`, `gore_arc` |
| Lợn cây | `BOAR-02` | Phì khói (nổi giận) | `snort` |
| Dây leo ký sinh | `VINE-01` | Quất dây | `whip`, `hit` |
| Dây leo ký sinh | `VINE-02` | Quấn chân / làm chậm | `telegraph`, `bind`, `slow` |

### 6.4. Kích thước, tốc độ và điểm neo

`offset` = độ dời để điểm neo trùng gốc node (đơn vị pixel, trục Y hướng lên, Sprite3D `centered = true`).

| Mã | Anim | Frame | Kích thước | fps | Lặp | Điểm neo trong khung | `offset` |
|---|---|---|---|---|---|---|---|
| `BEE-00` | `hit` | 5 | 32×32 | 20 | không | (16, 16) | `(0, 0)` |
| `BEE-00` | `dive_trail` | 4 | 16×48 | 14 | có | (8, 44) | `(0, 20)` |
| `BEE-00` | `venom` | 3 | 16×16 | 8 | có | (8, 8) | `(0, 0)` |
| `QBEE-01` | `telegraph` | 4 | 112×32 | 10 | có | (0, 16) | `(56, 0)` |
| `QBEE-01` | `streak` | 4 | 96×48 | 20 | có | (88, 24) | `(-40, 0)` |
| `QBEE-01` | `hit` | 6 | 48×48 | 20 | không | (24, 24) | `(0, 0)` |
| `QBEE-02` | `charge` | 4 | 32×32 | 12 | không | (16, 16) | `(0, 0)` |
| `QBEE-02` | `projectile` | 6 | 32×32 | 14 | có | (20, 16) | `(-4, 0)` |
| `QBEE-02` | `splash` | 6 | 64×48 | 16 | không | (32, 34) | `(0, 10)` |
| `QBEE-02` | `puddle_start` | 4 | 96×48 | 12 | không | (48, 26) | `(0, 2)` |
| `QBEE-02` | `puddle_loop` | 6 | 96×48 | 8 | có | (48, 26) | `(0, 2)` |
| `QBEE-02` | `puddle_end` | 4 | 96×48 | 10 | không | (48, 26) | `(0, 2)` |
| `QBEE-02` | `poisoned` | 4 | 32×32 | 8 | có | (16, 24) | `(0, 8)` |
| `QBEE-03` | `call` | 6 | 112×64 | 10 | có | (56, 40) | `(0, 8)` |
| `QBEE-03` | `spawn` | 6 | 48×48 | 12 | không | (24, 30) | `(0, 6)` |
| `QBEE-04` | `aura` | 6 | 96×96 | 10 | có | (48, 60) | `(0, 12)` |
| `QBEE-04` | `aura_back` | 6 | 96×96 | 10 | có | (48, 60) | `(0, 12)` |
| `QBEE-04` | `aura_front` | 6 | 96×96 | 10 | có | (48, 60) | `(0, 12)` |
| `QBEE-04` | `burst` | 6 | 128×96 | 16 | không | (64, 56) | `(0, 8)` |
| `STAG-00` | `slash` | 5 | 128×64 | 18 | không | (64, 58) | `(0, 26)` |
| `STAG-01` | `telegraph` | 4 | 192×48 | 10 | có | (0, 24) | `(96, 0)` |
| `STAG-01` | `dust` | 4 | 96×48 | 12 | có | (86, 36) | `(-38, 12)` |
| `STAG-01` | `impact` | 6 | 96×72 | 16 | không | (40, 48) | `(8, 12)` |
| `STAG-02` | `telegraph` | 4 | 64×32 | 10 | có | (32, 18) | `(0, 2)` |
| `STAG-02` | `rise` | 5 | 64×96 | 16 | không | (32, 88) | `(0, 40)` |
| `STAG-02` | `hold` | 4 | 64×96 | 6 | có | (32, 88) | `(0, 40)` |
| `STAG-02` | `retract` | 4 | 64×96 | 12 | không | (32, 88) | `(0, 40)` |
| `STAG-02` | `wall_rise` | 5 | 128×80 | 16 | không | (64, 74) | `(0, 34)` |
| `STAG-02` | `wall_hold` | 4 | 128×80 | 6 | có | (64, 74) | `(0, 34)` |
| `STAG-02` | `wall_retract` | 4 | 128×80 | 12 | không | (64, 74) | `(0, 34)` |
| `STAG-02` | `bind` | 4 | 48×32 | 8 | có | (24, 26) | `(0, 10)` |
| `STAG-03` | `charge` | 6 | 160×80 | 12 | có | (80, 56) | `(0, 16)` |
| `STAG-03` | `burst` | 8 | 224×112 | 16 | không | (112, 64) | `(0, 8)` |
| `STAG-03` | `scar` | 4 | 160×80 | 6 | không | (80, 44) | `(0, 4)` |
| `STAG-04` | `aura` | 6 | 160×160 | 10 | có | (80, 132) | `(0, 52)` |
| `STAG-04` | `aura_back` | 6 | 160×160 | 10 | có | (80, 132) | `(0, 52)` |
| `STAG-04` | `aura_front` | 6 | 160×160 | 10 | có | (80, 132) | `(0, 52)` |
| `STAG-04` | `roar` | 6 | 128×96 | 14 | không | (64, 48) | `(0, 0)` |
| `STAG-05` | `leaf_fall` | 8 | 128×128 | 10 | không | (64, 64) | `(0, 0)` |
| `STAG-05` | `crystal_pulse` | 6 | 48×48 | 10 | có | (24, 24) | `(0, 0)` |
| `WOLF-01` | `bite` | 4 | 48×32 | 16 | không | (24, 16) | `(0, 0)` |
| `WOLF-01` | `hit` | 4 | 32×32 | 16 | không | (16, 16) | `(0, 0)` |
| `WOLF-02` | `dust` | 4 | 64×32 | 12 | có | (56, 24) | `(-24, 8)` |
| `WOLF-03` | `howl` | 6 | 64×48 | 10 | không | (32, 28) | `(0, 4)` |
| `BOAR-01` | `paw_dust` | 4 | 48×24 | 10 | có | (30, 19) | `(-6, 7)` |
| `BOAR-01` | `trail` | 4 | 96×48 | 12 | có | (86, 34) | `(-38, 10)` |
| `BOAR-01` | `impact` | 6 | 96×72 | 16 | không | (40, 44) | `(8, 8)` |
| `BOAR-01` | `gore_arc` | 5 | 64×64 | 16 | không | (24, 48) | `(8, 16)` |
| `BOAR-02` | `snort` | 6 | 32×24 | 10 | không | (16, 20) | `(0, 8)` |
| `VINE-01` | `whip` | 5 | 96×48 | 16 | không | (8, 30) | `(40, 6)` |
| `VINE-01` | `hit` | 4 | 32×32 | 16 | không | (16, 16) | `(0, 0)` |
| `VINE-02` | `telegraph` | 4 | 64×24 | 10 | có | (32, 13) | `(0, 1)` |
| `VINE-02` | `bind` | 4 | 48×32 | 8 | có | (24, 26) | `(0, 10)` |
| `VINE-02` | `slow` | 4 | 32×16 | 8 | có | (16, 9) | `(0, 1)` |

Điểm neo của hiệu ứng mặt đất (`telegraph`, `puddle_*`, `scar`, `bind`, `call`, `aura_*`...) nằm đúng mặt đất, nên đặt `pos.y` = mặt đất (chân quái / chân người chơi).

## 7. Kịch bản skill (khớp anim quái ↔ VFX)

Lấy đúng như bản xem trước. Ký hiệu: **Q** = quái, **P** = người chơi/mục tiêu, `t = 0.3·d` nghĩa là tại 30% thời lượng anim của quái (`anim_length()`). "Cao 1.25 m" là cộng vào `y` so với chân. "Bám" = gắn làm con của node đó.

### Ong rừng (`bee`, BEE-00)

| Skill | Trình tự |
|---|---|
| Xà xuống chích | `fly_high` 0.5 s → `dive`. Ngay đầu `dive`: `dive_trail` bám Q, cao 1.25 m, kéo dài 0.7·d. Q lao tới P trong 0.65·d. Khi chạm: `hit` tại P cao 1.25 m, `venom` bám P cao 2.4 m trong 1.8 s (trúng độc). Hết anim → `idle` |
| Chích liên tiếp | `move` tới sát P → 2 lần `sting`: mỗi lần tại 0.5·d phát `hit` tại P cao 1.2 m và gây sát thương → `strafe` lùi ra → `idle` |

### Ong chúa (`queen_bee`, QBEE-01…04)

| Skill | Trình tự |
|---|---|
| Lao chích | `telegraph` (làn báo trước, neo ở đầu làn, hướng về P, có thể lặp/kéo dài 3 ô) trên đất 0.9 s, Q `idle`. → `dash`; tại 0.25·d: `streak` bám Q cao 2.2 m trong 0.4·d, Q lao tới P trong 0.3·d. Chạm: `hit` tại P cao 1.4 m. Q bay về chỗ cũ trong 0.45·d |
| Phóng độc | `spit`; ngay đầu: `charge` ở miệng/túi độc (lệch về phía P 0.7 m, cao 1.1 m). Tại 0.55·d: tạo đạn `projectile` bay tới P trong 0.6 s. Chạm: `splash` tại P, `puddle_start` trên đất → sau 0.33 s `puddle_loop` (vùng độc, 2.2 s, gây độc khi đứng trong) → `puddle_end`. P trúng: `poisoned` bám P cao 2.5 m trong 2.6 s |
| Triệu hồi ong rừng | `summon`; `call` bám Q trên đất suốt d + 0.6 s. Tại 0.5·d: `spawn` ở 3 điểm quanh Q (cách 2–3 m) → sau 0.45 s instance 3 con `bee` tại đó |
| Cuồng nộ | `set_phase(1)` (sang `queen_bee_phase2`) → `enrage` (lặp). `burst` bám Q cao 1.56 m. `aura_back` (VfxBack) + `aura_front` (VfxFront) bám Q, thấp hơn chân 9 px (−0.28 m), `scale` 1.35 (`pixel_size` 0.0422), giữ 2.6 s hoặc suốt trạng thái cuồng nộ |

### Mộc Hươu (`wood_stag`, STAG-00…05)

| Skill | Trình tự |
|---|---|
| Quét gạc | `walk` tới cách P ~3.7 m → `antler_swipe`. Tại 0.3·d: `slash` tại P (lệch về phía Q 0.6 m, cao 0.9 m), hướng về P → P bị đẩy lùi |
| Húc bằng sừng | `telegraph` (làn dài, neo ở đầu làn, hướng về P, kéo 2 ô) trên đất 1.1 s cùng lúc `charge_windup`. → `charge` (lặp): `dust` bám Q, lệch ra sau 1.9 m, trên đất. Q lao thẳng tới P trong 0.6 s. Chạm: `impact` tại P cao 0.3 m, đẩy P lùi |
| Rễ cây trỗi dậy | `root_summon`; `telegraph` (vết nứt) trên đất tại P và tại chỗ đặt tường, kéo 0.6·d. Tại 0.6·d: `rise` tại P + `wall_rise` cạnh P (cách ~2.8 m), gây sát thương. Sau 0.31 s: `hold` + `wall_hold` 1.5 s, `bind` bám P trên đất 1.5 s (trói). Sau đó `retract` + `wall_retract` |
| Xung kích tha hóa | `shockwave`; `charge` trên đất tại Q trong 0.5·d. Tại 0.5·d: `burst` trên đất tại Q (vòng xung kích, bán kính ~3.5 m). Sau 0.25 s: P trong vòng bị đẩy lùi. Rồi `scar` (vết nứt) tại Q 1.5 s |
| Cuồng nộ | `enrage`; `aura_back` (VfxBack) + `aura_front` (VfxFront) bám Q tại chân trong d + 1.5 s (hoặc suốt trạng thái cuồng nộ). Tại 0.3·d: `roar` cao 6.25 m (ngang đầu), lệch về phía mặt hươu 1.25 m |
| Chuyển giai đoạn | `crystal_pulse` bám Q (ngực: lệch về trước 0.9 m, cao 3.9 m) 1.6 s + `leaf_fall` ở gạc (cao 7.2 m) + anim `hurt`. Sau 0.9 s: `set_phase(phase+1)` → `enrage` 1.1 s → `idle` |

### Sói rừng / Sói Rễ Cây (`wolf`, WOLF-01…03)

| Skill | Trình tự |
|---|---|
| Cắn liên tiếp | `run` tới sát P, `dust` bám Q lệch ra sau 0.9 m trên đất. → `bite`: tại 0.3·d `bite` + `hit` tại P cao 1.25 m (sát thương lần 1); tại 0.6·d `bite` lần 2 cao 1.1 m. → `retreat`: `dust` 0.5 s tại chỗ nhảy, hướng ngược lại, Q lùi về |
| Hú gọi bầy | `howl`; tại 0.3·d: `howl` tại đầu sói (lệch về trước 0.3 m, cao 1.56 m). Gọi các con sói khác trong vùng |

### Lợn cây (`boar`, BOAR-01…02)

| Skill | Trình tự |
|---|---|
| Nổi giận | Trung lập dùng `idle`. Khi bị đánh lần đầu: `hurt` → `idle_angry` (lặp). `snort` (khói mũi) tại mõm (lệch về trước 1.2 m, cao 1.0 m), lặp mỗi 0.6 s trong lúc giận |
| Húc mạnh | `charge_windup` (cào chân 2 lần), `paw_dust` trên đất dưới chân trước suốt d. → `charge` (lặp): `trail` bám Q lệch ra sau 1.25 m trên đất; Q lao thẳng **một hướng cố định** (người chơi né sang bên). Chạm: `impact` tại P cao 0.6 m → `gore` + `gore_arc` tại P cao 0.3 m, đẩy P lùi mạnh. Trượt hết đường lao mà không trúng thì dừng, `idle_angry` |

### Dây leo ký sinh (`vine`, VINE-01…02)

| Skill | Trình tự |
|---|---|
| Phục kích | Mặc định `hidden` (nụ khép, thỉnh thoảng co giật). P vào tầm: `telegraph` trên đất tại Q 0.9 s; sau 0.4 s → `emerge` → `idle` |
| Quất dây | `whip`; tại 0.35·d: `whip` từ thân dây (lệch về phía P 0.6 m, cao 0.9 m), hướng về P. Tại 0.6·d: `hit` tại P cao 1.1 m |
| Quấn chân | `telegraph` trên đất tại P 0.7 s cùng lúc anim `bind`. Sau 0.7 s: `bind` + `slow` bám P trên đất 2 s (giảm tốc độ P) |

## 8. Mẹo và lưu ý

- Godot tự tạo file `.import` khi mở project; không cần chỉnh import (Texture mặc định Lossless là được, lọc Nearest đặt trên node).
- Sheet Mộc Hươu lớn nhất: 5120×12160 (dưới giới hạn 16384 của Godot).
- Đổi hướng trong lúc đang lặp (`walk`, `charge`, `run`) thì giữ vị trí anim như hàm `play()` ở mục 4.4 để chân không bị giật.
- Bóng đổ: dùng `Decal` hoặc mesh tròn mờ dưới chân, sprite không có bóng. Ong rừng và Ong chúa bay: chân chạm (`offset`) là điểm dưới bóng, nên đặt node ở mặt đất là sprite tự lơ lửng đúng độ cao.
- Hitbox gợi ý (theo chiều dài thân trong sprite, 32 px = 1 m): Ong rừng ~1 m, Sói ~2 m, Lợn cây ~2.3 m, Ong chúa ~2 m (cao ~4 m), Mộc Hươu ~4 m (cao đến gạc ~7 m), Dây leo ~1 m.
- Muốn quái to hơn/nhỏ hơn thì đổi `pixel_size` của cả Sprite3D lẫn VFX của nó theo cùng tỉ lệ.

## 9. Checklist cài nhanh một con quái

1. Tạo scene theo cây node ở mục 4.1 (node `Sprite3D` đúng tên).
2. Sprite3D: `pixel_size` 0.03125, `offset` theo bảng mục 2, billboard, Nearest, `alpha_cut` Discard.
3. AnimationPlayer: Load Library từ `animations/` (nhiều giai đoạn thì nạp đủ và đặt tên `phase1/2/3`).
4. Gắn script hiển thị (mục 4.4) và gọi `face_toward()` + `play()` từ AI.
5. Với mỗi skill: preload `vfx/<MA>/<MA>_frames.tres`, gọi `spawn_fx()` theo kịch bản mục 7 với `offset` ở bảng 6.4.
6. So lại với bản xem trước (trang "Thử hiệu ứng kỹ năng").
