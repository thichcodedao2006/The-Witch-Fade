# VFX Mộc Hươu (`MH-*`) và thân boss v2

Bộ VFX chính thức của Mộc Hươu, thay cho `vfx/MHV-*` và `vfx/STAG-*` cũ (chưa xoá).
- 44 sheet của design: `moc-huou/vfx/` (render bằng pixelfx, bảng màu theo giai đoạn trong `vfx_jobs.mjs`).
- 32 sheet bổ sung: `moc-huou/vfx_extra/` (cùng thư viện, công cụ ở `vfx_extra/tool/`).

## Trong thư mục `vfx_mh/`
- `MH-<mã>.png` + `.import` (Lossless, không mipmap, `detect_3d/compress_to=0`).
- `MH-<mã>_frames.tres`: `SpriteFrames`, animation `play` (đủ khung, đúng fps và cờ lặp). `MH-WALL_p2/p3` có thêm `rise`, `hold` (lặp), `retract`.
- `vfx_mh.json`: thông số từng mã (khung, fps, lặp, kích thước, `pivot`, `offset`, nguồn).
- Hậu tố `_p1/_p2/_p3` là bảng màu giai đoạn. Mã không có biến thể của giai đoạn đang đánh thì dùng biến thể gần nhất.

## Cài một hiệu ứng
`AnimatedSprite3D`, `sprite_frames = MH-<mã>_frames.tres`, `centered = true`, `offset` theo bảng (đưa điểm neo về gốc node),
`pixel_size` cùng thân boss (**0.0234375**), `billboard = Enabled`, `texture_filter = Nearest`, `shaded = off`.
Hiệu ứng hướng sang phải (SLASH, SEED, SPIKESHOT, LEAF, PETAL, ROAR, DUST, BEAM): `flip_h` khi quay trái, hoặc xoay theo vận tốc.
Sheet vẽ ở cỡ thư viện, nhỏ hơn thân boss; chỉnh `scale` của node để khớp bán kính chiêu.

| Mã | Nguồn | Khung @ fps | Kích thước | Neo (px) | `offset` | Dùng cho |
|---|---|---|---|---|---|---|
| `MH-BEAM_p1` | design | 18 @ 15 L | 225×85 | (10, 73) | `Vector2(102.5, 30.5)` | Tia Thái Dương các bản, Tia Hắc Tinh |
| `MH-BEAM_p2` | design | 18 @ 15 L | 223×85 | (9, 73) | `Vector2(102.5, 30.5)` | Tia Thái Dương các bản, Tia Hắc Tinh |
| `MH-BEAM_p3` | design | 18 @ 15 L | 225×85 | (10, 73) | `Vector2(102.5, 30.5)` | Tia Thái Dương các bản, Tia Hắc Tinh |
| `MH-BLOOM_p2` | design | 51 @ 15 | 102×111 | (50, 104) | `Vector2(1, 48.5)` | Độc Hoa, Mê Hoặc Hắc Tinh |
| `MH-BURST_p2` | design | 28 @ 15 | 157×141 | (82, 118) | `Vector2(-3.5, 47.5)` | Mạch Năng Lượng Nổ, hố đen sập, Lõi Hắc Tinh |
| `MH-BURST_p3` | design | 28 @ 15 | 158×141 | (83, 118) | `Vector2(-4, 47.5)` | Mạch Năng Lượng Nổ, hố đen sập, Lõi Hắc Tinh |
| `MH-CHARGE_p1` | design | 24 @ 15 L | 102×79 | (42, 75) | `Vector2(9, 35.5)` | Tụ năng lượng ở crown/mouth |
| `MH-CHARGE_p2` | design | 24 @ 15 L | 101×78 | (42, 75) | `Vector2(8.5, 36)` | Tụ năng lượng ở crown/mouth |
| `MH-CHARGE_p3` | design | 24 @ 15 L | 102×79 | (42, 75) | `Vector2(9, 35.5)` | Tụ năng lượng ở crown/mouth |
| `MH-CIRCLE_p2` | design | 60 @ 15 | 160×218 | (80, 192) | `Vector2(0, 83)` | Cột sáng chuyển giai đoạn |
| `MH-CIRCLE_p3` | design | 60 @ 15 | 164×218 | (82, 192) | `Vector2(0, 83)` | Cột sáng chuyển giai đoạn |
| `MH-CLOUD_p1` | design | 60 @ 15 L | 212×54 | (106, 43) | `Vector2(0, 16)` | Phấn Hoa Mê Hoặc, vùng độc Độc Hoa, vỏ bào tử |
| `MH-CLOUD_p2` | design | 60 @ 15 L | 212×53 | (106, 43) | `Vector2(0, 16.5)` | Phấn Hoa Mê Hoặc, vùng độc Độc Hoa, vỏ bào tử |
| `MH-CLOUD_p3` | design | 60 @ 15 L | 212×54 | (106, 43) | `Vector2(0, 16)` | Phấn Hoa Mê Hoặc, vùng độc Độc Hoa, vỏ bào tử |
| `MH-DRAIN_p2` | design | 34 @ 15 | 164×67 | (23, 62) | `Vector2(59, 28.5)` | Hút Sinh Lực |
| `MH-HIT_p1` | design | 9 @ 15 | 110×66 | (26, 55) | `Vector2(29, 22)` | Trúng đòn (người chơi) |
| `MH-HIT_p2` | design | 9 @ 15 | 108×65 | (24, 55) | `Vector2(30, 22.5)` | Trúng đòn (người chơi) |
| `MH-HIT_p3` | design | 9 @ 15 | 110×66 | (26, 55) | `Vector2(29, 22)` | Trúng đòn (người chơi) |
| `MH-HOLE_p2` | design | 60 @ 15 L | 167×121 | (82, 118) | `Vector2(1.5, 57.5)` | Hố Đen Mầm / Hắc Tinh, Siêu Tân Tinh |
| `MH-HOLE_p3` | design | 60 @ 15 L | 167×123 | (82, 119) | `Vector2(1.5, 57.5)` | Hố Đen Mầm / Hắc Tinh, Siêu Tân Tinh |
| `MH-IMPLODE_p2` | design | 26 @ 15 | 165×165 | (86, 86) | `Vector2(-3.5, 3.5)` | Hố đen sập (tùy chọn) |
| `MH-LAND_p3` | design | 25 @ 15 | 135×40 | (69, 27) | `Vector2(-1.5, 7)` | Bước Nhảy Hắc Tinh (tiếp đất) |
| `MH-LEAFSTORM_p1` | design | 36 @ 15 L | 99×90 | (48, 84) | `Vector2(1.5, 39)` | Lá Phi Đao, Lá Hồi Chuyển, Bão Cánh Hoa |
| `MH-LEAFSTORM_p3` | design | 36 @ 15 L | 99×91 | (48, 84) | `Vector2(1.5, 38.5)` | Lá Phi Đao, Lá Hồi Chuyển, Bão Cánh Hoa |
| `MH-NOVA_p3` | design | 58 @ 15 | 247×236 | (124, 198) | `Vector2(-0.5, 80)` | Siêu Tân Tinh |
| `MH-ORB_p2` | design | 48 @ 15 L | 127×137 | (63, 130) | `Vector2(0.5, 61.5)` | Khối năng lượng (Hố Đen, Sao Băng Lõi) |
| `MH-ORB_p3` | design | 48 @ 15 L | 128×138 | (64, 130) | `Vector2(0, 61)` | Khối năng lượng (Hố Đen, Sao Băng Lõi) |
| `MH-SLAM_p1` | design | 49 @ 15 | 235×168 | (118, 127) | `Vector2(-0.5, 43)` | Giậm, phanh sau cú lao, tiếp đất |
| `MH-SLAM_p2` | design | 49 @ 15 | 235×168 | (118, 127) | `Vector2(-0.5, 43)` | Giậm, phanh sau cú lao, tiếp đất |
| `MH-SLAM_p3` | design | 49 @ 15 | 235×168 | (118, 127) | `Vector2(-0.5, 43)` | Giậm, phanh sau cú lao, tiếp đất |
| `MH-SLEEP` | design | 36 @ 15 L | 41×53 | (13, 68) | `Vector2(7.5, 41.5)` | Trạng thái Ngủ |
| `MH-SNARE_p1` | design | 42 @ 15 | 111×50 | (56, 36) | `Vector2(-0.5, 11)` | Quấn quanh, Hạt Ký Sinh |
| `MH-SNARE_p2` | design | 42 @ 15 | 111×49 | (56, 36) | `Vector2(-0.5, 11.5)` | Quấn quanh, Hạt Ký Sinh |
| `MH-SNARE_p3` | design | 42 @ 15 | 111×50 | (56, 36) | `Vector2(-0.5, 11)` | Quấn quanh, Hạt Ký Sinh |
| `MH-SPIKE_p3` | design | 52 @ 15 | 244×140 | (114, 124) | `Vector2(8, 54)` | Gai Đất Hắc Tinh (gai pha lê) |
| `MH-SPORE_p1` | design | 49 @ 15 | 99×105 | (50, 93) | `Vector2(-0.5, 40.5)` | Bào Tử Ngủ, Bom Hạt |
| `MH-SPORE_p2` | design | 49 @ 15 | 97×104 | (50, 93) | `Vector2(-1.5, 41)` | Bào Tử Ngủ, Bom Hạt |
| `MH-STAR_p2` | design | 39 @ 15 | 164×152 | (93, 134) | `Vector2(-11, 58)` | Mưa Gai, Lõi Hắc Tinh |
| `MH-STAR_p3` | design | 39 @ 15 | 167×153 | (94, 134) | `Vector2(-10.5, 57.5)` | Mưa Gai, Lõi Hắc Tinh |
| `MH-SUN_p3` | design | 60 @ 15 L | 104×103 | (53, 51) | `Vector2(-1, -0.5)` | Thái Dương Hắc Tinh, Siêu Tân Tinh |
| `MH-THORN_p1` | design | 37 @ 15 | 192×68 | (19, 57) | `Vector2(77, 23)` | Rễ thẳng, Rễ Truy Đuổi, Giậm Rễ Gai, Rừng Gai, Lồng Rễ, Rễ lan |
| `MH-THORN_p2` | design | 37 @ 15 | 192×68 | (19, 57) | `Vector2(77, 23)` | Rễ thẳng, Rễ Truy Đuổi, Giậm Rễ Gai, Rừng Gai, Lồng Rễ, Rễ lan |
| `MH-THORN_p3` | design | 37 @ 15 | 192×68 | (19, 57) | `Vector2(77, 23)` | Rễ thẳng, Rễ Truy Đuổi, Giậm Rễ Gai, Rừng Gai, Lồng Rễ, Rễ lan |
| `MH-TORNADO_p2` | design | 30 @ 15 L | 149×156 | (76, 147) | `Vector2(-1.5, 69)` | Lốc Cỏ |
| `MH-AURABACK_p2` | mới | 36 @ 15 L | 109×105 | (56, 97) | `Vector2(-1.5, 44.5)` | Linh Thú Cuồng Nộ, lớp sau |
| `MH-AURAFRONT_p2` | mới | 36 @ 15 L | 105×109 | (54, 102) | `Vector2(-1.5, 47.5)` | Linh Thú Cuồng Nộ, lớp trước |
| `MH-BLOOM_p3` | mới | 51 @ 15 | 102×112 | (50, 104) | `Vector2(1, 48)` | Độc Hoa, Mê Hoặc Hắc Tinh |
| `MH-DUST_p1` | mới | 18 @ 15 L | 100×32 | (93, 28) | `Vector2(-43, 12)` | Bụi khi lao (lặp, văng về trái) |
| `MH-DUST_p2` | mới | 18 @ 15 L | 100×32 | (93, 28) | `Vector2(-43, 12)` | Bụi khi lao (lặp, văng về trái) |
| `MH-DUST_p3` | mới | 18 @ 15 L | 100×32 | (93, 28) | `Vector2(-43, 12)` | Bụi khi lao (lặp, văng về trái) |
| `MH-IMPACT_p1` | mới | 15 @ 15 | 158×116 | (63, 89) | `Vector2(16, 31)` | Cú lao trúng |
| `MH-IMPACT_p2` | mới | 15 @ 15 | 156×113 | (61, 87) | `Vector2(17, 30.5)` | Cú lao trúng |
| `MH-IMPACT_p3` | mới | 15 @ 15 | 159×117 | (64, 90) | `Vector2(15.5, 31.5)` | Cú lao trúng |
| `MH-LEAFFALL_p2` | mới | 31 @ 15 | 183×177 | (82, 52) | `Vector2(9.5, -36.5)` | Lá rụng chuyển GĐ1→2 |
| `MH-LEAFSTORM_p2` | mới | 36 @ 15 L | 99×90 | (48, 84) | `Vector2(1.5, 39)` | Lá Phi Đao, Lá Hồi Chuyển, Bão Cánh Hoa |
| `MH-LEAF_p1` | mới | 6 @ 15 L | 41×16 | (32, 8) | `Vector2(-11.5, 0)` | Đạn lá phi đao |
| `MH-LEAF_p2` | mới | 6 @ 15 L | 41×16 | (32, 8) | `Vector2(-11.5, 0)` | Đạn lá phi đao |
| `MH-PETAL_p3` | mới | 6 @ 15 L | 40×16 | (32, 8) | `Vector2(-12, 0)` | Đạn cánh hoa |
| `MH-ROAR_p2` | mới | 16 @ 15 | 190×129 | (21, 65) | `Vector2(74, 0.5)` | Sóng gầm (Khu Rừng Trỗi Dậy, chuyển GĐ3) |
| `MH-ROAR_p3` | mới | 16 @ 15 | 190×129 | (21, 65) | `Vector2(74, 0.5)` | Sóng gầm (Khu Rừng Trỗi Dậy, chuyển GĐ3) |
| `MH-SEED_p1` | mới | 12 @ 15 L | 101×50 | (77, 25) | `Vector2(-26.5, 0)` | Đạn hạt |
| `MH-SEED_p2` | mới | 12 @ 15 L | 97×48 | (76, 23) | `Vector2(-27.5, -1)` | Đạn hạt |
| `MH-SEED_p3` | mới | 12 @ 15 L | 100×49 | (76, 24) | `Vector2(-26, -0.5)` | Đạn hạt |
| `MH-SLASH-A_p1` | mới | 15 @ 15 | 67×54 | (4, 46) | `Vector2(29.5, 19)` | Quét gạc, phương án A (ba vệt) |
| `MH-SLASH-A_p2` | mới | 15 @ 15 | 64×52 | (4, 45) | `Vector2(28, 19)` | Quét gạc, phương án A (ba vệt) |
| `MH-SLASH-A_p3` | mới | 15 @ 15 | 67×54 | (4, 46) | `Vector2(29.5, 19)` | Quét gạc, phương án A (ba vệt) |
| `MH-SLASH-B_p1` | mới | 33 @ 15 | 122×64 | (56, 58) | `Vector2(5, 26)` | Quét gạc, phương án B (lưỡi liềm) |
| `MH-SLASH-B_p2` | mới | 33 @ 15 | 120×63 | (55, 58) | `Vector2(5, 26.5)` | Quét gạc, phương án B (lưỡi liềm) |
| `MH-SLASH-B_p3` | mới | 33 @ 15 | 122×64 | (56, 58) | `Vector2(5, 26)` | Quét gạc, phương án B (lưỡi liềm) |
| `MH-SPIKEFALL_p2` | mới | 34 @ 15 | 139×205 | (79, 189) | `Vector2(-9.5, 86.5)` | Gai rơi (Mưa Gai, Lõi Hắc Tinh) |
| `MH-SPIKEFALL_p3` | mới | 34 @ 15 | 139×205 | (79, 189) | `Vector2(-9.5, 86.5)` | Gai rơi (Mưa Gai, Lõi Hắc Tinh) |
| `MH-SPIKESHOT_p1` | mới | 12 @ 15 L | 138×31 | (127, 13) | `Vector2(-58, -2.5)` | Đạn gai gỗ |
| `MH-SPIKESHOT_p2` | mới | 12 @ 15 L | 138×31 | (127, 13) | `Vector2(-58, -2.5)` | Đạn gai gỗ |
| `MH-SPIKESHOT_p3` | mới | 12 @ 15 L | 138×31 | (127, 13) | `Vector2(-58, -2.5)` | Đạn gai gỗ |
| `MH-WALL_p2` | mới | 46 @ 15 · `rise` 0–6, `hold` 7–36, `retract` 37–45 | 106×77 | (53, 69) | `Vector2(0, 30.5)` | Tường rễ / bụi dây leo |
| `MH-WALL_p3` | mới | 46 @ 15 · `rise` 0–6, `hold` 7–36, `retract` 37–45 | 106×78 | (53, 69) | `Vector2(0, 30)` | Tường rễ / bụi dây leo |

## Thân boss v2 (`spritesheets_v2/`, `animations/wood_stag_v2_phase*_animations.tres`)
- 3 giai đoạn × 15 animation × 8 hướng: `idle`, `paw`, `walk`, `charge_windup`, `charge`, `skid`, `antler_swipe`, `root_summon`, `shockwave`, `beam`, `throw`, `enrage`, `leap`, `hurt`, `death`. Đủ cho mọi chiêu trong artifact bộ chiêu, không thiếu animation nào.
- `idle`, `paw` lấy bản vẽ tay trong atlas bàn giao (`moc-huou/handover/`), 13 animation còn lại dựng từ rig (trùng từng pixel với atlas).
- Mỗi animation một PNG: hàng = hướng, cột = khung. Library đặt `hframes`, `vframes`, `frame`, `texture` cho node `Sprite3D`. Lặp: `idle`, `paw`, `walk`, `charge`.
- Khung GĐ1, GĐ2: 384×384, chân tại (192, 354) → `offset = Vector2(0, 162)`. GĐ3: 448×448, chân tại (224, 418) → `offset = Vector2(0, 194)`.
- `pixel_size = 0.0234375` (đã playtest so với nhân vật mới). Đổi khoảng cách trong artifact bộ chiêu (60 px/m) sang mét trong game: nhân 1,40625.
- `wood_stag_v2_points.json`: điểm phát VFX từng khung, `p<GĐ>.anims.<anim>.dirs.<hướng>[khung] = [mouth_x, mouth_y, crown_x, crown_y]`, tính bằng px từ chân (x phải, y xuống). Đổi ra mét: nhân `pixel_size`, đảo dấu y. `hit_frame` là khung gây sát thương.
