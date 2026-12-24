# MOC-09 Rừng Gai Trỗi Dậy – VFX (bản refactor 06/12/2026)

Preview đã duyệt: https://claude.ai/artifact/JwtpmETR8RqhCRPKxJ7HBa

## Bản 24/12/2026 (đang dùng)

Preview đã duyệt: https://claude.ai/artifact/BQTY8H8QquTjt7PJ6GRxYQ

`forest_field.tscn` chỉ dùng sheet bảng màu trong `spritesheets_idx/` (nguồn: `spritesheets/`, job: `tools/sprite_palette/jobs/moc09.json`), pixel_size 0.0234375:

| Sheet | Lưới | Nội dung |
|---|---|---|
| `MOC-09_big.png` | 6×4 | thân gai lớn: 5 kiểu trơ, 5 kiểu có lá, 2 kiểu xiên quái (mỗi kiểu 2 ô: ngả phải, ngả trái) |
| `MOC-09_mid.png` | 6×2 | thân vừa: 3 trơ, 3 có lá |
| `MOC-09_small.png` | 9×4 | gai thấp, gai nhỏ phía trước, 8 bụi cỏ |
| `MOC-09_canopy.png` | 9×6 | tán cây, mỗi hàng 9 nấc: nở, xanh, vàng, nâu, rụng |
| `MOC-09_lawn.png` | 1×1 | thảm cỏ và khe nứt trên mặt đất |

Tâm ô so với gốc gai ghi ở các hằng `OFF_*`, `TIP`, `BRANCH` trong `forest_field.gd`: vẽ lại sheet thì phải sửa theo.
`MOC-09_fx_*` vẫn dùng (linh thú, bụi, lá, choáng, trúng đòn). `MOC-09_ground_*` không còn chỗ nào dùng; `MOC-09_forest_sheet.png` chỉ còn icon của `jungle_skill.tres` dùng.
Phần dưới mô tả bản 06/12.

Bộ cũ (`MOC-09_sheet.png`, `MOC-09_frames.tres`, `MOC-09_particles.png`, `particle_*.png`) vẫn giữ nguyên cho `jungle_skill` cũ; có thể xoá khi skill mới chạy.

## File

| File | Nội dung | pixel_size |
|---|---|---|
| `MOC-09_forest_sheet.png` + `MOC-09_forest_frames.tres` | đại thụ `oak`, `oak2`, cây non `oak_young`, `oak_young2` (rise / idle / wither), bụi gai `bramble`, `bramble2`, rễ quắn `vine_a/b/c` (grow / idle / wither), gai đâm `thorn_hit` | 0.025 (billboard) |
| `MOC-09_fx_sheet.png` + `MOC-09_fx_frames.tres` | linh thú `stag_in` / `stag_loop` / `stag_out`, `dust`, `leaf`, `pebble` (3 khung = 3 kiểu, không chạy anim), `stun` (lá xoay), `exhausted`, `poof` (quái kẹt → Dead), `hit` | 0.025 (billboard) |
| `MOC-09_ground_sheet.png` + `MOC-09_ground_frames.tres` | `crack_grow` (12 khung), `crack_pulse`, `zone_open` / `zone` / `zone_fade`, `burst_wave`, vòng giới hạn `rim_3`, `rim_4`, `rim_5`, `rim_4_5`, `rim_6` | 0.03125 (decal nằm phẳng, `axis = Y`) |
| `MOC-09_vfx.json` | toàn bộ thông số dưới đây (ô, gốc, offset, fps) | |
| `MOC-09_cracks.json` | toạ độ các khe nứt (m, cho bán kính 5 m) để rải rễ quắn dọc khe | |

## Anim

`anchor` là điểm chân / tâm trong ô (px). `offset` = (w/2 − ax, ay − h/2): giá trị đặt vào `AnimatedSprite3D.offset` (cùng quy ước với `impact_offset` của HOA-07) để gốc rơi đúng chân / tâm node.

| Anim | Sheet | Ô | Gốc | offset | Khung · fps |
|---|---|---|---|---|---|
| `bramble_rise` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 6 · 16 |
| `bramble_idle` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 4 · 6 · lặp |
| `bramble_wither` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 6 · 12 |
| `bramble2_rise` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 6 · 16 |
| `bramble2_idle` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 4 · 6 · lặp |
| `bramble2_wither` | forest | 96×64 | (48, 60) | (0.0, 28.0) | 6 · 12 |
| `vine_a_grow` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 14 |
| `vine_a_idle` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 4 · 7 · lặp |
| `vine_a_wither` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 12 |
| `vine_b_grow` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 14 |
| `vine_b_idle` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 4 · 7 · lặp |
| `vine_b_wither` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 12 |
| `vine_c_grow` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 14 |
| `vine_c_idle` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 4 · 7 · lặp |
| `vine_c_wither` | forest | 56×76 | (28, 72) | (0.0, 34.0) | 6 · 12 |
| `thorn_hit` | forest | 48×80 | (24, 77) | (0.0, 37.0) | 10 · 18 |
| `oak_rise` | forest | 232×216 | (116, 208) | (0.0, 100.0) | 6 · 16 |
| `oak_idle` | forest | 232×216 | (116, 208) | (0.0, 100.0) | 4 · 6 · lặp |
| `oak_wither` | forest | 232×216 | (116, 208) | (0.0, 100.0) | 6 · 12 |
| `oak2_rise` | forest | 216×224 | (108, 216) | (0.0, 104.0) | 6 · 16 |
| `oak2_idle` | forest | 216×224 | (108, 216) | (0.0, 104.0) | 4 · 6 · lặp |
| `oak2_wither` | forest | 216×224 | (108, 216) | (0.0, 104.0) | 6 · 12 |
| `oak_young_rise` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 6 · 16 |
| `oak_young_idle` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 4 · 6 · lặp |
| `oak_young_wither` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 6 · 12 |
| `oak_young2_rise` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 6 · 16 |
| `oak_young2_idle` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 4 · 6 · lặp |
| `oak_young2_wither` | forest | 168×168 | (84, 162) | (0.0, 78.0) | 6 · 12 |
| `stag_in` | fx | 256×224 | (128, 220) | (0.0, 108.0) | 8 · 12 |
| `stag_loop` | fx | 256×224 | (128, 220) | (0.0, 108.0) | 6 · 8 · lặp |
| `stag_out` | fx | 256×224 | (128, 220) | (0.0, 108.0) | 8 · 12 |
| `dust` | fx | 32×24 | (16, 22) | (0.0, 10.0) | 6 · 16 |
| `leaf` | fx | 8×8 | (4, 4) | (0.0, 0.0) | 4 · 10 · lặp |
| `pebble` | fx | 6×6 | (3, 3) | (0.0, 0.0) | 3 · 1 |
| `stun` | fx | 32×20 | (16, 19) | (0.0, 9.0) | 6 · 10 · lặp |
| `exhausted` | fx | 24×24 | (12, 22) | (0.0, 10.0) | 4 · 6 · lặp |
| `poof` | fx | 48×48 | (24, 40) | (0.0, 16.0) | 7 · 14 |
| `hit` | fx | 40×40 | (20, 20) | (0.0, 0.0) | 6 · 20 |
| `crack_grow` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 12 · 16 |
| `crack_pulse` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 4 · 8 · lặp |
| `zone_open` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 7 · 18 |
| `zone` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 4 · 6 · lặp |
| `zone_fade` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 6 · 10 |
| `burst_wave` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 6 · 18 |
| `rim_3` | ground | 208×208 | (104, 104) | (0.0, 0.0) | 1 · 1 |
| `rim_4` | ground | 272×272 | (136, 136) | (0.0, 0.0) | 1 · 1 |
| `rim_5` | ground | 336×336 | (168, 168) | (0.0, 0.0) | 1 · 1 |
| `rim_4_5` | ground | 304×304 | (152, 152) | (0.0, 0.0) | 1 · 1 |
| `rim_6` | ground | 400×400 | (200, 200) | (0.0, 0.0) | 1 · 1 |

## Ghi chú dùng trong code

- **Decal mặt đất** vẽ cho r = 5 m. Mức / cấp khác: `scale = r / 5` (Lv2 mức 3: 6 m → 1,2). Vết nứt: giữ `scale = r_max / 5` cố định và chọn khung `crack_grow` theo tầm nứt hiện tại: `frame = clamp(round(reach / (5·scale·1,05) · 12) − 1, 0, 11)` (3 m ≈ khung 6). Khi gồng nhấp nháy bằng alpha 0,8–1.
- **Vòng giới hạn** không phóng: dùng `rim_3` / `rim_4` / `rim_5` (Lv1), `rim_3` / `rim_4_5` / `rim_6` (Lv2).
- **Linh thú** billboard, đặt sau người chơi 1 m (xa camera) và nâng 0,3 m; không bị lớp tối phủ (như người chơi ở HOA-07).
- **Rễ quắn**: mọc mỗi khoảng 1 m dọc các khe chính (path có điểm đầu gần tâm) khi vết nứt lan tới; mỗi lần lên mức, vòng rễ cũ héo và một vòng mới mọc ở bán kính mới (cách nhau ~1,15 m).
- **Rừng lúc bùng**: đại thụ lớp ngoài r + 0,5 (cách 1,5 m), lớp mép r − 0,1 (0,8 m, đại thụ xen cây non), lớp trong r − 0,9 (0,95 m, cây non), thêm ~0,5 cây / m² bên trong, chừa vòng trống 1,6 m quanh người chơi; một lối hẹp phía camera (|x| < 0,9 m) chỉ có bụi gai và rễ. Cây đứng trước người chơi mà che người chơi thì mờ còn 40 %. Mọc từ tâm ra trong 0,28 s, lật ngang ngẫu nhiên, scale 0,9–1,1.
- **Import**: giữ texture Lossless, tắt mipmap, không nén VRAM khi dùng 3D (như các sheet MOC-07), lọc Nearest.
