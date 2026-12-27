# Horse (`assets/characters/horse/`) — Hướng Dẫn Tách Lớp, Đồng Bộ `MountSocket` & Collision Khi Lên/Cưỡi Ngựa

Tài liệu này mô tả cấu trúc tài nguyên của **Ngựa (`horse`)** kết hợp với bộ animation cưỡi ngựa của **Phù Thủy (`new_witch`)**, đồng thời ghi rõ các lưu ý bắt buộc về **Z-order tách 2 vật thể**, **điểm neo `MountSocket`**, và **Collision** khi ghép vào Godot 4.

---

## 1. Cấu trúc file trong dự án

```text
assets/characters/horse/
├── README.md                                  (tài liệu này)
├── spritesheets/
│   ├── horse_idle.png                         (192×192, 8f × 8 hướng, 6 fps, loop)
│   ├── horse_walk.png                         (192×192, 8f × 8 hướng, 10 fps, loop)
│   ├── horse_drink.png                        (192×192, 12f × 8 hướng, 8 fps, loop)
│   ├── horse_graze.png                        (192×192, 12f × 8 hướng, 8 fps, loop)
│   ├── horse_gallop.png                       (192×192, 8f × 8 hướng, 14 fps, loop)
│   ├── horse_anims.json                       (cấu hình anim chuẩn dự án)
│   ├── horse_spritesheets.json                (kèm tọa độ pixel 2D `mount_socket_px` từng frame)
│   └── mount_sync_manifest.json               (bảng ghép cặp clip, các pha & sự kiện collision)
└── animations/                                (nơi lưu `horse_animations.tres` khi tạo trong Godot Editor)

assets/characters/new_witch/spritesheets/      (các clip cưỡi ngựa của Phù Thủy tách lớp Back/Front)
├── new_witch_mount_back.png / _front.png      (192×192, 10f × 8 hướng, 8 fps, non-loop)
├── new_witch_ride_idle_back.png / _front.png  (192×192, 8f × 8 hướng, 6 fps, loop)
├── new_witch_ride_walk_back.png / _front.png  (192×192, 8f × 8 hướng, 10 fps, loop)
├── new_witch_ride_gallop_back.png / _front.png(192×192, 8f × 8 hướng, 14 fps, loop)
└── new_witch_dismount_back.png / _front.png   (192×192, 10f × 8 hướng, 8 fps, non-loop)
```

- **Thứ tự 8 hàng hướng chuẩn dự án (`wood_stag` / `new_witch`):**
  `down (0) → down_right (1) → right (2) → up_right (3) → up (4) → up_left (5) → left (6) → down_left (7)`.
- **File nguồn Blender 3D tách riêng (để chỉnh sửa hoặc thêm clip mới):** lưu tại `Claude outputs/horse_rig_kit/` gồm `horse_meshy_separate.blend` (có bone `MountSocket` gắn trên `Spine_Mid`), `witch_rider_separate.blend`, `horse_witch_mounted_sync.blend` và `horse_final_preview.html`.

---

## 2. Nguyên tắc tách 2 vật thể & Z-order 3 lớp (chống xuyên chân/xé hình)

Toàn bộ spritesheet của `horse` và bộ cưỡi ngựa của `new_witch` được render trên **cùng khung `192×192 px` (`ortho_scale = 4.15`, `ground_y = 141`, `pivot = [96, 141]`)** nên khi xếp chồng trong Godot **đặt `offset = (0, 0)` (hoặc cùng 1 offset chung)** sẽ khớp pixel tuyệt đối ở cả 8 hướng:

```text
MountedEntity (CharacterBody2D / Node2D hoặc CharacterBody3D với 3 Sprite3D)
├── WitchBackSprite   (z_index = -1 / render_priority = 0) -> new_witch_<anim>_back.png
├── HorseSprite       (z_index =  0 / render_priority = 1) -> horse_<paired_anim>.png
└── WitchFrontSprite  (z_index = +1 / render_priority = 2) -> new_witch_<anim>_front.png
```

- **`new_witch_<anim>_front.png`** được render bằng **3D Holdout** theo đúng thân ngựa và yên ngựa trong Blender: phần bị thân ngựa che khuất (chân xa, thân người khi đứng bên kia lưng ngựa) tự động trong suốt; chỉ chân gần, áo choàng và hai tay nắm dây cương đè lên trước `HorseSprite`.
- **`new_witch_<anim>_back.png`** là lớp toàn thân đứng phía sau `HorseSprite`, giúp phần chân xa dưới bụng hoặc thân người lúc đứng bên kia ngựa vẫn hiển thị tự nhiên.
- Khi ngựa đứng/ăn cỏ/uống nước/chạy một mình, chỉ cần ẩn `WitchBackSprite` và `WitchFrontSprite`.
- **Nếu dùng `Sprite3D` (giống `new_witch` & `owl`):** đặt `texture_filter = Nearest`, `billboard = Enabled`, `ground_y = 141` (`offset.y = 192/2 - (192 - 141) = 45` hoặc căn theo `pixel_size = 0.0182`, `offset = (0, 66)` giống `wood_stag`).

---

## 3. Những chú ý BẮT BUỘC về Collision khi làm Lên Ngựa (`mount`) & Xuống Ngựa (`dismount`)

### 3.1. Kiểm tra khoảng trống xung quanh (Clearance Check) TRƯỚC khi khóa Mount / Dismount
- Phù thủy luôn bước lên và bước xuống ở **phía bên trái thân ngựa** (`+X` local của ngựa, khoảng cách `~0.58 m` từ tâm yên).
- **Trước khi bắt đầu `mount` hoặc `dismount`:**
  - Bắn kiểm tra vùng trống (`ShapeCast2D` / `ShapeCast3D` hoặc `intersect_shape`) bán kính **`~0.75 m`** tại vị trí bên trái ngựa theo hướng mặt hiện tại.
  - Nếu vướng tường, hàng rào, đá hoặc gốc cây:
    - Khi **`mount`**: không khóa ngay tại chỗ kẹt; dịch nhẹ (motion warp ngắn ~`0.15s`) nhân vật/ngựa ra vị trí thoáng trước khi vào `MountStart`.
    - Khi **`dismount`**: **chặn xuống ngựa vào tường** (hoặc kiểm tra vị trí trống dự phòng phía đối diện/phía sau) để tránh nhân vật chui vào collider tường.

### 3.2. Tắt va chạm đẩy nhau giữa Người và Ngựa & chuyển sang Hitbox tổng
- **Không để 2 collider đẩy nhau trong lúc lên/xuống ngựa:**
  1. **Frame `0` của `mount` (`MountStart`: frame `0..5`):**
     - Tắt va chạm giữa Player và Horse (`player.add_collision_exception_with(horse)` hoặc tắt collision layer/mask của Player).
     - Khóa input di chuyển tự do của Player; trong pha `MountStart` (`f0..f5`) có thể cho phép **hủy (`cancel`)** nếu trúng đòn nặng rồi trả Player về trạng thái đứng bộ + bật lại collision.
  2. **Frame `6` của `mount` (`MountLand`: frame `6..9`):**
     - Chuyển sang **1 Hitbox tổng (`MountedCollisionShape`)** bao gọn chân ngựa (tắt collider rời của Player) để di chuyển mượt qua lối hẹp mà không bị 2 collider chồng nhau gây giật.
     - Neo vị trí logic của Player theo `Horse.global_position` (có thể đọc thêm `mount_socket_px` trong `horse_spritesheets.json` nếu cần gắn VFX/đèn/vũ khí đúng vị trí yên).
  3. **Khi đang cưỡi (`ride_idle`, `ride_walk`, `ride_gallop`):**
     - Chỉ **Horse Controller** chạy `move_and_slide()` với `MountedCollisionShape`; tắt physics movement riêng của Player.
  4. **Frame `0` của `dismount` (`DismountStart`: frame `0..5`):**
     - Phanh ngựa về vận tốc `0` (`horse_idle`), kiểm tra clearance bên trái rồi phát đồng bộ `horse_idle` + `new_witch_dismount_back/front`.
  5. **Frame `7` của `dismount` (`DismountLand`: frame `6..9`):**
     - Đặt vị trí Player tại điểm tiếp đất bên trái ngựa và bật lại collider độc lập của Player.
     - **Chống kẹt collider sau khi xuống:** chỉ gọi `player.remove_collision_exception_with(horse)` khi khoảng cách giữa 2 hitbox lớn hơn `~0.35 m` (hoặc sau khi kết thúc frame `9` và không còn overlap).

---

## 4. Đồng bộ State Machine & Pha Frame (Godot 4)

```text
[OnFoot] --(Interact + Clearance OK)--> [MountStart (f0..5, hủy được)]
   --> [MountLand (f6..9)] --> [ride_idle] <--> [ride_walk] <--> [ride_gallop]
   --(Dismount + Clearance OK)--> [DismountStart (f0..5)] --> [DismountLand (f6..9)] --> [OnFoot]
```

Khi chuyển giữa `ride_walk` (8f) và `ride_gallop` (8f), luôn đồng bộ cùng `frame` và `frame_progress` cho cả 3 sprite trong cùng 1 bước để nhịp nảy của Phù Thủy không bao giờ lệch pha với nhịp chân ngựa:

```gdscript
func play_synced_ride(ride_state: String, dir_name: String, preserve_phase: bool = false) -> void:
    var horse_anim := "idle"
    if ride_state == "ride_walk":
        horse_anim = "walk"
    elif ride_state == "ride_gallop":
        horse_anim = "gallop"

    var f := horse_sprite.frame if preserve_phase else 0
    var p := horse_sprite.frame_progress if preserve_phase else 0.0

    horse_sprite.play("%s_%s" % [horse_anim, dir_name])
    witch_back.play("%s_back_%s" % [ride_state, dir_name])
    witch_front.play("%s_front_%s" % [ride_state, dir_name])

    if preserve_phase:
        horse_sprite.set_frame_and_progress(f, p)
        witch_back.set_frame_and_progress(f, p)
        witch_front.set_frame_and_progress(f, p)
```

---

## 5. Đồng bộ màu sắc & ánh sáng

- Toàn bộ lớp Phù Thủy (`new_witch_*_back/front.png`) sử dụng đúng bảng màu gốc của `assets/characters/new_witch/spritesheets/new_witch_idle.png` (áo choàng xanh rêu ô-liu, áo lót kem, thắt lưng đỏ sẫm, da ấm, viền `#1B1411`).
- Lớp Ngựa (`horse_*.png`) dùng ánh sáng mềm dịu đồng bộ độ sáng với `new_witch_idle.png` và tông nâu óc chó hài hòa với `wood_stag` & `owl`, giữ nguyên dáng ngựa tự nhiên kết hợp khối 3D và đường cơ giải phẫu rõ nét.
