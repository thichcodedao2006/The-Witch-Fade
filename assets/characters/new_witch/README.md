# new_witch — nhân vật chính (tạo hình v6)

Thiếu niên du mục, mũ trùm ô liu, áo choàng vải mềm (mô phỏng vật lý), gi-lê da, đai đỏ.
Thư mục này có cùng cấu trúc với `assets/characters/witch` để thay thế nhân vật cũ.

## Cấu trúc

```
assets/characters/new_witch/
  animations/new_witch_animations.tres      AnimationLibrary: 240 animation = 30 anim × 8 hướng
  spritesheets/new_witch_<anim>.png         30 sheet: cột = khung, hàng = 8 hướng, ô 160 × 160
  spritesheets/new_witch_anims.json         frames, fps, loop, size, impact_frame của từng anim
  spritesheets/new_witch_spritesheet.json   danh mục sheet + thứ tự hướng
  dialog_portraits/new_witch_<biểu cảm>.png 11 chân dung 256 × 256, nền trơn #7AA896
  dialog_portraits/nobg/new_witch_<biểu cảm>.png   bản nền trong suốt
  dialog_portraits/new_witch_portraits_sheet.png   2816 × 256 (11 ô)
dialog/characters/new_witch.dch             nhân vật Dialogic (default + 11 biểu cảm)
dialog/timelines/new_witch_intro.dtl        đoạn thoại mẫu dùng đủ 11 biểu cảm
```

Thứ tự hàng (hướng) trong mọi sheet: `down, down_right, right, up_right, up, up_left, left, down_left`.
Tên animation trong thư viện: `<anim>_<hướng>`, ví dụ `sprint_up_left`, `fire_atk4_heavy_right`.

## Danh sách animation

| Nhóm | Anim (số khung · fps · lặp) |
|---|---|
| Di chuyển | idle (8·8·lặp), walk (8·10·lặp), sprint (8·14·lặp), dash_roll (12·20), fall (6·10·lặp), land (12·16) |
| Đòn thường Hỏa | fire_atk1 (7·14), fire_atk2 (6·15), fire_atk3 (9·15), fire_atk4_heavy (13·14), fire_dash_strike (8·16) |
| Đòn thường Mộc | leaf_atk1 (7·14), leaf_atk2 (7·15), leaf_atk3_fan (9·15), leaf_atk4_heavy (13·14) |
| Kỹ năng Mộc | cast_target (9·12), cast_ground (9·12), whip (9·14), root_kneel (13·16), seed_flick (12·16), spore_pray_start (6·16), spore_pray_loop (6·10·lặp), spore_pray_end (6·14), counter_stance (6·10·lặp), counter_burst (7·14) |
| Kỹ năng Hỏa | channel_start (4·14), channel_loop (6·14·lặp), punch (10·16), charge (6·16), shoulder_bash (8·16, khung trúng 2; hướng trái dùng vai phải dẫn) |
| Tối thượng | ult_moc_ritual_start (6·14), ult_moc_ritual (6·10·lặp), ult_moc_gather (6·14·lặp), ult_moc_burst (ghép từ ult_moc_release + kneel_rise), ult_moc_exhausted (6·8·lặp), ult_moc_rise (kneel_rise, khung 7–11), ult_moc_charge (8·10·lặp, cũ), ult_moc_release (12·14, cũ), ult_hoa_charge (8·10·lặp), ult_hoa_release (13·14), exhausted (6·6·lặp) |
| Khác | hurt (6·14), death (10·10) |

Khung trúng đòn (để bật hitbox / hiệu ứng) nằm ở `impact_frame` trong `new_witch_anims.json`.
Nhân vật chạy tại chỗ: phần di chuyển do code đảm nhận.

## Cài đặt trong Godot

1. **Import:** mở dự án trong Godot Editor để editor tự import các file PNG. Không cần chỉnh import, vì ảnh đã dùng filter Nearest theo thiết lập mặc định của dự án.
2. **Sprite3D của người chơi** (`scenes/player/player.tscn` → node `Sprite3D`):
   - **Texture:** đặt `texture` = `spritesheets/new_witch_idle.png`, `hframes = 8`, `vframes = 8`. Animation sẽ tự đổi texture, hframes và vframes khi chạy.
   - **Offset:** bản witch cũ dùng ô 128 với chân ở y ≈ 107 và `offset = (0, 22)`, tức chân nằm dưới gốc node khoảng 21 px. Với ô 160, chân ở y = 136, đặt `offset = Vector2(0, 35)` để chân đứng đúng chỗ như witch cũ.
   - **Kích thước:** nhân vật mới cao khoảng 96 px, witch cũ khoảng 70 px. Giữ `pixel_size = 0.03125` thì nhân vật to hơn witch khoảng 1,35 lần. Muốn cao bằng witch thì đặt khoảng `0.023`.
3. **AnimationPlayer:** trong AnimationPlayer của người chơi, thay thư viện `witch_animations.tres` bằng `animations/new_witch_animations.tres`. Nếu muốn code cũ chạy được ngay, giữ tên thư viện như cũ.
4. **Tên anim trong code:** code cũ gọi `idle / walk / sprint / dash / attack_staff / cast_heal / cast_ult`. Cần đổi sang tên mới:
   - `dash` → `dash_roll`
   - `attack_staff` → chuỗi `fire_atk1..4` hoặc `leaf_atk1..4` (4 nhịp; đánh ngay sau dash dùng `fire_dash_strike`)
   - `cast_heal` / `cast_ult` → các anim kỹ năng và tối thượng tương ứng trong bảng trên
5. **Hội thoại (Dialogic):**
   - `dialog/characters/new_witch.dch` đã khai báo đủ portrait: `default, neutral, happy, angry, sad, surprised, disappointed, indifferent, funny, talk_0, talk_1, talk_2`.
   - Trong timeline viết `new_witch (happy): ...`. Có thể dùng luân phiên `talk_0/1/2` để làm khẩu hình khi nói.
   - Khung thoại hiện tại là `ui_style.tres` (khung 448 × 76, `portrait_stretch_factor` 0.22). Chân dung 256 sẽ tự thu nhỏ vừa khung. Muốn chân dung to hơn thì tăng `portrait_stretch_factor` hoặc chiều cao khung.
   - Để thay nhân vật cũ trong các timeline có sẵn, đổi `witch:` thành `new_witch:`, hoặc trỏ portrait của `witch.dch` sang các ảnh trong thư mục này.

## Ghi chú kỹ thuật

- **Không gộp thành một tấm spritesheet:** 29 anim × 8 hướng × 160 px cao tới 37 120 px, vượt giới hạn texture 16 384 px của Godot. Vì vậy mỗi animation trỏ tới sheet riêng qua track `Sprite3D:texture`.
- **Nguồn dựng:** sprite được render từ mô hình 3D SDF, có khung xương 11 xương. Áo choàng mô phỏng vải Verlet trên lưới 9 × 10 hạt, có trọng lực, gió ngược hướng di chuyển và va chạm với thân, chân và đất. Camera nghiêng 35°, bảng màu 4 sắc độ.
- **Bộ công cụ bake:** nằm ngoài dự án (hero3d.py, hero_rig.py, cloth.py, anims.py, retarget.py, portrait.py), nên không ảnh hưởng tới build game.
- **MOC-09, sửa 24/12/2026:** ult_moc_burst dùng ult_moc_release (khung thứ ba, 0,14 s: hai tay bung, gai đâm) rồi khuỵu bằng kneel_rise; ult_moc_exhausted vẽ lại: quỳ một gối, một tay chống gối, thở mệt; ult_moc_rise dùng kneel_rise. Sheet ult_moc_burst và ult_moc_rise cũ không còn anim nào trỏ tới.
- **MOC-09 Rừng Gai Trỗi Dậy (06/12/2026):** ult_moc_ritual_start (khung 4: hai bàn tay áp đất) → ult_moc_ritual (lặp, nghi thức) → ult_moc_gather (lặp, gồng) → ult_moc_burst (khung 2: bật người, rừng bùng; khung 7 đã khụy gối) → ult_moc_exhausted (lặp, khụy gối tay chống đùi) → ult_moc_rise (đứng dậy). Bake bằng rig dựng lại từ hero3d.py (áo choàng xoay theo thân, không chạy mô phỏng vải). ult_moc_charge / ult_moc_release cũ giữ nguyên, có thể xoá khi không còn dùng.
