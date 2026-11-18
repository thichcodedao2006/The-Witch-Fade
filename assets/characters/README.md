# Characters

Mỗi nhân vật có một thư mục riêng:

```
assets/characters/<nhan_vat>/
├── spritesheets/       sprite sheet gốc của từng anim + <nhan_vat>_anims.json (số frame, fps, lặp)
├── dialog_portraits/   chân dung hội thoại: từng biểu cảm 1 file + 1 sheet gộp
└── animations/         <nhan_vat>_animations.tres  (AnimationLibrary cho AnimationPlayer)
```

## Sprite sheet

- Hàng = hướng, theo thứ tự: `down, down_right, right, up_right, up, up_left, left, down_left`.
- Cột = frame.
- Cả 8 hướng được vẽ riêng, không lật gương. Phù thủy luôn cầm trượng ở tay trái.

| Nhân vật | Khung | Chân chạm y | Gợi ý cho Sprite3D |
|---|---|---|---|
| witch | 128×128 | 106 | `pixel_size = 0.03125` (cao khoảng 2,2 m; muốn 2,0 m như cáo thì đặt `0.028`), `offset = (0, 42)`, `texture_filter = Nearest`, `billboard = Enabled` |
| owl | 64×64 | khoảng 53 | `pixel_size = 0.04` (cao khoảng 1 m), `offset = (0, 21)`, `texture_filter = Nearest`, `billboard = Enabled` |

## AnimationLibrary

- Tên anim theo quy cách `action_name_direction`, ví dụ `idle_down`, `walk_down_right`, `attack_staff_up_left`, `cast_ult_left`.
- Phù thủy có 7 action × 8 hướng = 56 anim: `idle, walk, sprint, dash, attack_staff, cast_heal, cast_ult`.
- Cú có 2 action × 8 hướng = 16 anim: `idle, move`.
- Mỗi anim có 4 track: `Sprite3D:texture`, `Sprite3D:hframes`, `Sprite3D:vframes`, `Sprite3D:frame`. Các track đều là discrete.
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
