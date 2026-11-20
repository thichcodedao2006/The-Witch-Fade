# VFX hệ Hỏa (HOA) — hướng dẫn cài đặt cho dev

Thư mục này dùng cùng định dạng với `assets/vfx/moc/MOC-XX`. Nội dung skill lấy theo tài liệu *Hệ thống Skill – Chapter 1 Khu Mộc*, mục 5.

## 1. Cấu trúc

```
assets/vfx/hoa/
├── README.md
├── HOA-00/   Tàn Lửa (Ember)                  — đòn nền
├── HOA-01/   Phóng Hỏa (Flamethrower)         — S1
├── HOA-02/   Hỏa Tốc (Flame Charge)           — S2
├── HOA-03/   Lốc Lửa (Fire Spin)              — S3
└── HOA-07/   Hỏa Ngục Bùng Nổ (Blast Burn)    — Tối thượng
```

Mỗi thư mục `HOA-XX/` có đúng các file như `MOC-XX/`:

| File | Nội dung |
|---|---|
| `HOA-XX_sheet.png` | Spritesheet. Mỗi animation là 1 hàng, lề 4 px, khoảng cách giữa các khung 4 px |
| `HOA-XX_frames.tres` | `SpriteFrames`: mỗi khung là 1 `AtlasTexture` cắt từ sheet, đã đặt sẵn tên anim, fps, loop |
| `HOA-XX_particles.png` | 4 hạt particle trên 1 dải 68×16 |
| `particle_0.png` … `particle_3.png` | Từng hạt 12×12 dùng cho `GPUParticles3D` / `CPUParticles3D`: 0 = tia lửa, 1 = lưỡi lửa, 2 = chớp sáng, 3 = tro/khói |

Các thư mục cũ `ember/`, `flame_charge/`, `flamethrower/` không xóa, để tham khảo. Code mới nên trỏ sang `HOA-XX/`.

| Cũ | Mới |
|---|---|
| `hoa/ember/ember_cast`, `ember_projectile`, `ember_impact` | `HOA-00` → `cast`, `fly`, `hit` |
| `hoa/flamethrower/flamethrower_start/loop/end/hit`, `burn_status` | `HOA-01` → `start`, `loop`, `end`, `hit`; Thiêu đốt chuyển sang `HOA-00` → `burn` |
| `hoa/flame_charge/aura_*`, `dash`, `ground_fire`, `impact` | `HOA-02` → `aura`, `dash`, `trail_*`, `hit` |

## 2. Cài đặt nhanh (giống skill Mộc)

1. Tạo node `AnimatedSprite3D`.
2. Đặt `Sprite Frames` = `res://assets/vfx/hoa/HOA-XX/HOA-XX_frames.tres`.
3. Thiết lập:
   - `Billboard` = Enabled (hiệu ứng nằm trên đất vẫn billboard vì hình đã vẽ phối cảnh elip).
   - `Texture Filter` = Nearest.
   - `Shaded` = off.
   - `Alpha Cut` = Disabled (để giữ viền mờ của khói).
4. `pixel_size` gốc là **0.03125**, cùng tỉ lệ với nhân vật Witch (frame 128). Nếu cần khớp đúng hitbox thì dùng giá trị ở mục 4.
5. Phát animation:
   ```gdscript
   $Fx.play(&"start")
   await $Fx.animation_finished   # chỉ phát ra với anim không lặp
   $Fx.play(&"loop")
   ```
   Anim có `loop = 0` sẽ dừng ở khung cuối và phát `animation_finished`. Khi đó `queue_free()` hoặc ẩn node.

### Gốc tọa độ (`offset`)

Sprite3D có `centered = true`. Dùng `offset` (đơn vị pixel, trục Y hướng lên) để đưa điểm neo về gốc node:

| Anim | Kích thước | Điểm neo trong khung | `offset` |
|---|---|---|---|
| Khung 48×48 (cast, fly, hit, aura…) | 48×48 | tâm | (0, 0) |
| HOA-00 `trail` | 40×16 | đầu vệt ở mép phải | (-18, 0) |
| HOA-00 `burn` | 32×32 | chân lửa y = 27 | (0, 11) |
| HOA-01 `start/loop/end` | 112×56 | miệng phun (4, 28) | (52, 0) |
| HOA-02 `aura` | 48×48 | chân nhân vật (24, 41) | (0, 17) |
| HOA-02 `dash` | 112×48 | đầu cầu lửa (96, 26) | (-40, 2) |
| HOA-02 `trail_*` | 80×32 | mặt đất y = 24 | (0, 8) |
| HOA-03 `telegraph/rise/loop/fade` | 112×88 | tâm vòng (56, 62) | (0, 18) |
| HOA-03 `drop` | 48×72 | mặt đất y = 64 | (0, 28) |
| HOA-07 `blast` | 96×128 | mặt đất (48, 112) | (0, 48) |
| HOA-07 `telegraph`, `scorch` | 80×40 | tâm (40, 22) | (0, -2) |

### Hướng

Các hình có hướng (`fly`, `trail`, `start/loop/end` của HOA-01, `dash`) đều vẽ hướng sang **phải (+X màn hình)**. Với billboard:
- Lật `flip_h` khi bắn sang trái.
- Hoặc xoay `rotation.z` của Sprite3D theo góc hướng chiếu lên màn hình.

Đặt `offset` trước rồi mới xoay, để hình xoay quanh điểm neo.

## 3. Danh sách animation

### HOA-00 — Tàn Lửa (cầu lửa 6 m, 0,7 s/phát; 15% Thiêu đốt)
| Anim | Khung | Kích thước | FPS | Lặp | Dùng khi |
|---|---|---|---|---|---|
| `cast` | 4 | 48×48 | 16 | – | Tụ lửa ở đầu gậy (0,25 s) |
| `fly` | 6 | 48×48 | 12 | ✔ | Cầu lửa bay |
| `trail` | 4 | 40×16 | 12 | ✔ | Vệt đuôi phía sau `fly` (tùy chọn) |
| `hit` | 6 | 48×48 | 20 | – | Trúng địch / hết tầm |
| `burn` | 3 | 32×32 | 8 | ✔ | **Trạng thái Thiêu đốt** trên địch (dùng chung cho mọi skill Hỏa) |
| `mark` | 4 | 32×32 | 6 | ✔ | **Hỏa Ấn** (đủ 3 tầng Thiêu đốt), đặt trên đầu địch |

### HOA-01 — Phóng Hỏa (nón 4 m, vận tối đa 1,5 s, 6 nhịp)
| Anim | Khung | Kích thước | FPS | Lặp | Dùng khi |
|---|---|---|---|---|---|
| `start` | 4 | 112×56 | 18 | – | Bắt đầu phun |
| `loop` | 6 | 112×56 | 14 | ✔ | Trong lúc giữ nút |
| `end` | 4 | 112×56 | 16 | – | Thả nút / hết 1,5 s / hết Mana |
| `hit` | 4 | 48×48 | 16 | – | Mỗi nhịp trúng địch |

### HOA-02 — Hỏa Tốc (lao 5 m xuyên địch, vệt lửa 3 s)
| Anim | Khung | Kích thước | FPS | Lặp | Dùng khi |
|---|---|---|---|---|---|
| `aura` | 4 | 48×48 | 12 | ✔ | Lửa bao người khi lao. Đặt **sau** nhân vật (`sorting_offset` âm hoặc `render_priority` thấp hơn) |
| `dash` | 4 | 112×48 | 20 | ✔ | Vệt lao, gắn vào nhân vật |
| `trail_start` | 3 | 80×32 | 14 | – | Vệt lửa trên đất bùng lên |
| `trail_loop` | 4 | 80×32 | 8 | ✔ | Vệt lửa cháy 3 s |
| `trail_end` | 3 | 80×32 | 10 | – | Vệt lửa tắt |
| `hit` | 4 | 48×48 | 20 | – | Lao xuyên qua địch |
| `empower` | 3 | 32×32 | 8 | ✔ | Buff "skill kế tiếp +15%", hiện trên đầu nhân vật đến khi dùng skill |

Vệt lửa 5 m: rải 3 đoạn `trail_*` cách nhau khoảng 2,25 m dọc đường lao (mỗi đoạn rộng khoảng 72 px). Cho mỗi đoạn bắt đầu ở một khung ngẫu nhiên (`frame = randi() % 4`) để không bị đồng bộ.

### HOA-03 — Lốc Lửa (tường lửa vòng bán kính 2,5 m, tầm 7 m, 3 s)
| Anim | Khung | Kích thước | FPS | Lặp | Dùng khi |
|---|---|---|---|---|---|
| `telegraph` | 4 | 112×88 | 10 | ✔ | Vòng báo vị trí khi đang ngắm |
| `rise` | 5 | 112×88 | 18 | – | Tường lửa dựng lên |
| `loop` | 6 | 112×88 | 12 | ✔ | Tường lửa xoáy (3 s, Lv2 4 s) |
| `fade` | 4 | 112×88 | 10 | – | Hết thời gian |
| `cross_hit` | 4 | 48×48 | 16 | – | Địch băng qua tường (nhận 40 sát thương) |
| `drop` | 4 | 48×72 | 14 | – | Quái bay chạm tường bị rơi xuống đất |

Vòng lửa trong hình có bán kính ngang 50 px.

### HOA-07 — Hỏa Ngục Bùng Nổ (chuỗi nổ dọc đường 12 m)
| Anim | Khung | Kích thước | FPS | Lặp | Dùng khi |
|---|---|---|---|---|---|
| `telegraph` | 4 | 80×40 | 12 | ✔ | Đất nứt tại mỗi điểm nổ, khoảng 0,2 s trước khi nổ |
| `blast` | 8 | 96×128 | 18 | – | Cột nổ |
| `scorch` | 4 | 80×40 | 6 | – | Đất cháy sém sau nổ. Đặt dưới `blast` |
| `exhausted` | 4 | 32×32 | 6 | ✔ | **Cái giá: kiệt sức 2 s**. Khói trên đầu Witch, tắt sau 2 s |

Ghép chuỗi nổ: 6 điểm cách nhau 2 m trên đường 12 m. Mỗi điểm trễ 0,12 s so với điểm trước, theo thứ tự `telegraph` (0,2 s) → `blast` → `scorch`.

```gdscript
for i in 6:
    var p := origin + dir * (1.0 + i * 2.0)
    get_tree().create_timer(i * 0.12).timeout.connect(_spawn_blast.bind(p))
```

## 4. `pixel_size` đề xuất để khớp tầm trong tài liệu

| Hiệu ứng | Số đo trong hình | Tầm thiết kế | `pixel_size` |
|---|---|---|---|
| HOA-01 nón | ~104 px | 4 m | 0.0385 |
| HOA-03 vòng | đường kính 100 px | 5 m | 0.05 |
| Các hiệu ứng còn lại | — | — | 0.03125 |

Nếu không muốn đổi `pixel_size`, có thể giữ 0.03125 và chỉnh `scale` của node theo cùng tỉ lệ (HOA-01 ×1.23, HOA-03 ×1.6).

## 5. Ghi chú

- `.import` do Godot tự tạo khi mở dự án. Không cần chỉnh tay.
- Các `.tres` chưa có `uid`; Godot sẽ tự gán khi lưu lần đầu.
- Phản ứng **Bùng Cháy** (nổ vòng 2,5 m) có thể tạm dùng `HOA-07/blast` scale 0.6 cho đến khi có VFX riêng.
