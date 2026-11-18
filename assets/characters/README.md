# Characters

Mỗi nhân vật có một thư mục riêng:

```
assets/characters/<nhan_vat>/
├── spritesheets/       <nhan_vat>_spritesheet.png  (MỘT sheet chung chứa toàn bộ anim)
│                       <nhan_vat>_spritesheet.json (bố cục: hàng bắt đầu của từng anim, số frame, fps, lặp)
├── dialog_portraits/   chân dung hội thoại: từng biểu cảm 1 file + 1 sheet gộp
└── animations/         <nhan_vat>_animations.tres  (AnimationLibrary cho AnimationPlayer)
```

## Sprite sheet chung

- Mỗi anim chiếm 8 hàng liền nhau, mỗi hàng là một hướng theo thứ tự: `down, down_right, right, up_right, up, up_left, left, down_left`.
- Cột = frame. Anim nào ít frame hơn số cột thì các ô thừa bên phải để trống.
- Chỉ số frame trong Godot: `frame = (hàng_bắt_đầu_của_anim + chỉ_số_hướng) * hframes + chỉ_số_frame`.

| Nhân vật | Khung | hframes × vframes | Kích thước sheet | Thứ tự anim (mỗi anim 8 hàng) |
|---|---|---|---|---|
| witch | 128×128 | 9 × 56 | 1152×7168 | idle, walk, sprint, dash, attack_staff, cast_heal, cast_ult |
| owl | 64×64 | 6 × 16 | 384×1024 | idle, move |

Cả 8 hướng được vẽ riêng, không lật gương. Phù thủy luôn cầm trượng ở tay trái.

### Gợi ý cho Sprite3D

| Nhân vật | Chân chạm y | pixel_size | offset |
|---|---|---|---|
| witch | 106 | `0.03125` (cao khoảng 2,2 m; muốn đúng 2,0 m như cáo thì đặt `0.028`) | `(0, 42)` |
| owl | khoảng 53 | `0.03125` (khoảng 0,8 m) hoặc `0.04` (khoảng 1 m) | `(0, 21)` |

Đặt thêm `texture_filter = Nearest` và `billboard = Enabled`.

## AnimationLibrary

- Tên anim theo quy cách `action_name_direction`, ví dụ `idle_down`, `walk_down_right`, `attack_staff_up_left`, `cast_ult_left`.
- Phù thủy có 7 action × 8 hướng = 56 anim: `idle, walk, sprint, dash, attack_staff, cast_heal, cast_ult`.
- Cú có 2 action × 8 hướng = 16 anim: `idle, move`.
- Mỗi anim có 4 track discrete: `Sprite3D:texture` (luôn là sheet chung), `Sprite3D:hframes`, `Sprite3D:vframes`, `Sprite3D:frame`.
- Track trỏ tới node tên `Sprite3D` nằm ngay dưới root node của AnimationPlayer.
- `idle`, `walk`, `sprint`, `move` tự lặp. Các anim còn lại chạy một lần.

### Cách dùng

1. Chọn AnimationPlayer, mở tab Animation, bấm **Animation → Manage Animations… → Load Library**.
2. Chọn `<nhan_vat>_animations.tres`. Có thể để library tên rỗng hoặc đặt tên như `witch`.
3. Trong code, gọi:
   ```gdscript
   anim_player.play("walk_down_right")        # library tên rỗng
   anim_player.play("witch/walk_down_right")  # library tên "witch"
   ```
