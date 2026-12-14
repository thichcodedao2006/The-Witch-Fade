# VFX Mộc Hươu bản mới (`MHV-*`)

Bake từ `mh_vfx.js` của artifact “Mộc Hươu – bộ chiêu hệ Mộc” (bản xem lại: artifact “Mộc Hươu – xem lại VFX”). Thay thế hoàn toàn bộ `STAG-00…05` cũ. Kiểm tra bằng Godot 4.7: cả 104 `SpriteFrames` nạp được, số frame và kích thước khung đúng.

## 1. Chép vào dự án

Chép **cả 36 thư mục `MHV-*`** vào:

```
res://assets/monsters/moc/wood_stag/vfx/
```

(nằm cạnh `STAG-00…05`; khi code xong và không còn dùng STAG thì xóa STAG.) Đường dẫn trong `.tres` đã trỏ sẵn tới vị trí này. Nếu đặt chỗ khác thì phải sửa `path=` trong từng `.tres`.

File `.png.import` kèm theo đã đặt sẵn **Lossless, không mipmap, Detect 3D = tắt**, giống sheet STAG đang dùng. Không có file `.import` thì Godot sẽ tự nén VRAM khi thấy texture dùng trên `Sprite3D`, làm vỡ hạt pixel.

## 2. Trong mỗi thư mục

| File | Nội dung |
|---|---|
| `<MÃ>_p1_sheet.png`, `_p2_`, `_p3_` | Sheet của từng giai đoạn (bảng màu GĐ1 Thần Hộ Rừng / GĐ2 tha hóa / GĐ3 Hắc Tinh) |
| `<MÃ>_p1_frames.tres`, `_p2_`, `_p3_` | `SpriteFrames` của từng giai đoạn. **Tên animation giống nhau ở cả 3 file**, nên code chỉ cần đổi file theo `phase` |
| `MHV-SLEEP_sheet.png` / `_frames.tres` | Chữ Z bay, không theo giai đoạn |
| `MHV-NOVA_p3_*` | Siêu Tân Tinh, chỉ có GĐ3 |

Tách file theo giai đoạn để **chỉ nạp bảng màu đang dùng**: nạp cả 3 cùng lúc thì tốn gấp 3 VRAM.

Frame được **cắt sát và xếp khít** trên sheet, rồi trả về khung gốc bằng `AtlasTexture.margin`. Vì vậy `get_frame_texture().get_size()` vẫn là khung đầy đủ trong bảng, và **mọi animation của cùng một mã dùng chung khung + điểm neo**: một `offset` cho cả mã, đổi animation không bị nhảy.

## 3. Cài một hiệu ứng (giống mục 6.2 README quái Mộc)

- `AnimatedSprite3D`, `billboard` = Enabled, `texture_filter` = Nearest, `shaded` = off, `alpha_cut` = Disabled.
- `pixel_size` = **0.03125** (cùng tỉ lệ với thân boss), `centered` = true.
- `offset` = cột `offset` trong bảng dưới (điểm neo trùng gốc node; trục Y hướng lên). Cũng có trong `vfx_offsets.json`.
- `L` = animation lặp; còn lại chạy 1 lần rồi phát `animation_finished`. `BLOOM` chạy xong thì đứng ở frame cuối (hoa nở giữ nguyên đến khi vùng độc hết).
- Điểm neo:
  - Hiệu ứng **trên mặt đất** (gai, tường rễ, hoa, nổ đất, nện đất, mây phấn, lốc, gai pha lê, cột sáng, bụi): neo = **điểm chạm đất**, đặt node ở mặt đất.
  - Hiệu ứng **trên không** (`HIT`, `EBURST`, `CHARGE`, `SUN`, `ORB`, `HOLE`, `PULSE`, `ROAR`, `LEAFFALL`, `SLASH`, đạn): neo = **tâm hiệu ứng**, đặt node đúng điểm phát (miệng / đỉnh đầu giữa hai gạc của boss, hoặc vị trí trúng).
  - `HOLE`: tâm là lõi đen; artifact vẽ hố cao hơn mặt đất 40 px (≈ 1,25 m).
  - `AURA`: `back` vẽ sau thân boss (`sorting_offset = -1`), `front` vẽ trước (`+1`), cùng neo ở chân boss.
- Lật trái/phải: `SLASH`, `DUST` vẽ hướng sang phải. Khi cần hướng trái thì đặt `flip_h = true` và đảo dấu `offset.x`.

## 4. Đạn (`MHV-PROJ`)

| Anim | Cách dùng |
|---|---|
| `leaf_spin` (8f, 16 fps, lặp) | Lá xoay một vòng mỗi 0,5 s, không cần xoay sprite |
| `petal_spin` (8f, 16 fps, lặp) | Cánh hoa xoay nửa vòng mỗi 0,5 s (hình đối xứng) |
| `seed_dir` (16f, không chạy) | 16 hướng bay, frame `i` = góc `i × 22,5°` trên màn hình, 0° = sang phải, chiều kim đồng hồ (y hướng xuống). Đặt `frame` theo hướng vận tốc **đã chiếu lên màn hình**, không gọi `play()`. Hạt có sẵn vệt ngắn phía sau |
| `spike_dir` (16f, không chạy) | Gai gỗ, quy ước như `seed_dir`. Gai rơi thẳng xuống dùng frame 4 (90°) |

Chọn frame theo hướng:

```gdscript
var screen_dir := cam.unproject_position(pos + vel.normalized()) - cam.unproject_position(pos)
var idx := int(round(fposmod(screen_dir.angle(), TAU) / (TAU / 16.0))) % 16
proj_sprite.frame = idx
```

## 5. Những gì KHÔNG bake (sẽ làm trong Godot khi code boss)

Các hiệu ứng này dài ngắn theo khoảng cách hoặc theo vị trí lúc chạy nên không đưa vào spritesheet được:

- Tia năng lượng (`MHV.beam`): Tia Thái Dương, Tia Truy Kích, Tia Hắc Tinh. Sẽ làm bằng mesh + shader.
- Tia gọi chiêu bay vòng cung (`MHV.bolt`) và vệt đạn (`MHV.trail`). Sẽ làm bằng `Line`/trail mesh + đầu sáng.
- Làn báo cú lao (`MHV.lineTele`), vòng tròn báo vùng, sóng rễ lan, ô bàn cờ Gai Đất, nón Bào Tử Ngủ. Sẽ làm bằng decal/shader mặt đất (tái dùng `queen_ground_marker.gdshader`).
- Dây Hút Sinh Lực, hạt phấn bay từ đỉnh đầu, vùng tối núp sau bụi: shader/particle.
- Sợi linh khí từ mắt, 24 tia ngọc ngực GĐ3: sẽ bake cùng spritesheet thân boss khi có rig.

## 6. Lưu ý

- **Ánh sáng cộng:** artifact vẽ quầng sáng bằng chế độ cộng (`lighter`) trên nền tối. Sheet lưu alpha bình thường nên trên nền game sáng, quầng sáng sẽ dịu hơn một chút. Nếu muốn rực hơn cho `CHARGE`, `SUN`, `EBURST`, `PILLAR` thì đặt material `blend_mode = Add` cho riêng các hiệu ứng đó.
- **Hiệu ứng lặp** đã chỉnh tốc độ nhỏ cho tròn chu kỳ, frame cuối nối liền frame đầu. Hình và màu giữ nguyên.
- **Cột sáng `PILLAR`:** cột năng lượng cắt còn 380 px (bản gốc 600 px, phần trên luôn ra khỏi màn hình) để sheet nhẹ hơn.
- **Tỉ lệ:** bake đúng tỉ lệ artifact dùng cho từng chiêu (cột `sc` trong `vfx_meta.json`). Hiệu ứng dùng nhiều cỡ khác nhau có bản `-S` / `-L`. `CHARGE`, `SUN`, `HOLE` trong artifact phóng to dần theo thời gian chiêu: chỉnh `scale` của node, không cần sheet khác.
- **VRAM** (RGBA không nén), nếu chỉ nạp các mã mà giai đoạn đó dùng (cột GĐ trong bảng): GĐ1 ≈ 46 MB, GĐ2 ≈ 129 MB, GĐ3 ≈ 182 MB. Nặng nhất là `NOVA` (41 MB), `PILLAR` (28 MB), `LEAFSTORM`, `SUN`, `AURA`. Nên nạp theo giai đoạn khi chuyển GĐ và giải phóng bảng màu cũ.

## 7. Bảng mã

`f` = số frame, `@` = fps (speed trong SpriteFrames), `L` = lặp. Khung tính bằng pixel sprite (32 px = 1 m).

| Mã | Hiệu ứng | Animation | Khung | Điểm neo | `offset` | GĐ dùng | Dùng ở chiêu |
|---|---|---|---|---|---|---|---|
| `MHV-THORN` | Cụm gai rễ (cỡ thường) | `tele` 10f @18 L · `rise` 10f @20 · `hold` 9f @12 L · `retract` 6f @20 | 139×143 | (69, 113) | `Vector2(0.5, 41.5)` | 1·2·3 | Rễ thẳng, Rễ Truy Đuổi, Giậm Rễ Gai, Rừng Gai Cuồng Nộ, Lồng Rễ, Rễ lan, rễ quanh chỗ giậm |
| `MHV-THORN-S` | Cụm gai rễ (cỡ nhỏ) | `tele` 10f @18 L · `rise` 10f @20 · `hold` 9f @12 L · `retract` 6f @20 | 87×90 | (43, 71) | `Vector2(0.5, 26)` | 1·2·3 | Rễ dọc đường lao, vòng rễ sóng lan, rễ phụ |
| `MHV-WALL` | Tường rễ / bụi dây leo | `rise` 8f @16 · `hold` 20f @8 L · `retract` 6f @16 | 266×145 | (123, 113) | `Vector2(10, 40.5)` | 2·3 | Khu Rừng Trỗi Dậy, Thái Dương Hắc Tinh (bụi để núp) |
| `MHV-SNARE` | Rễ quấn chân | `rise` 6f @16 · `hold` 18f @12 L | 56×71 | (28, 60) | `Vector2(0, 24.5)` | 1·2·3 | Trạng thái Quấn quanh, Hạt Ký Sinh bám |
| `MHV-BLOOM` | Hoa độc nở | `play` 22f @12 | 124×141 | (58, 129) | `Vector2(4, 58.5)` | 2·3 | Độc Hoa, Mê Hoặc Hắc Tinh |
| `MHV-SPORE` | Vỏ hạt → nổ bào tử | `play` 26f @12 | 281×160 | (155, 134) | `Vector2(-14.5, 54)` | 1·2·3 | Bào Tử Ngủ |
| `MHV-SPORE-S` | Vỏ hạt → nổ bào tử (nhỏ) | `play` 26f @12 | 155×93 | (84, 74) | `Vector2(-6.5, 27.5)` | 1·2·3 | Bom Hạt |
| `MHV-CRYSTAL` | Gai pha lê trồi | `play` 23f @16 | 67×119 | (36, 108) | `Vector2(-2.5, 48.5)` | 3 | Gai Đất Hắc Tinh |
| `MHV-SLASH` | Lưỡi liềm quét gạc | `play` 8f @20 | 361×160 | (137, 89) | `Vector2(43.5, 9)` | 1·2·3 | Quét Gạc Lá, Húc sừng, Húc + giậm, Húc (cuồng nộ) |
| `MHV-HIT` | Trúng đòn | `play` 7f @20 | 194×209 | (79, 111) | `Vector2(18, 6.5)` | 1·2·3 | Mọi đòn trúng người chơi, đích của tia gọi chiêu |
| `MHV-IMPACT` | Va chạm mạnh | `play` 9f @20 | 243×223 | (131, 111) | `Vector2(-9.5, -0.5)` | 1·2·3 | Cú lao trúng người chơi, húc vỡ chướng ngại |
| `MHV-BURST` | Nổ đất | `play` 12f @16 | 203×113 | (101, 74) | `Vector2(0.5, 17.5)` | 1·2·3 | Giậm chân, Dậm Liên Hoàn, nổ Bom Hạt, hố đen sập |
| `MHV-BURST-L` | Nổ đất lớn | `play` 12f @16 | 323×180 | (161, 118) | `Vector2(0.5, 28)` | 3 | Bước Nhảy Hắc Tinh, Siêu Tân Tinh |
| `MHV-SLAM-S` | Nện đất nhỏ | `play` 14f @16 | 125×50 | (62, 26) | `Vector2(0.5, 1)` | 2·3 | Gai rơi chạm đất (Mưa Gai, Lõi Hắc Tinh) |
| `MHV-SLAM` | Nện đất | `play` 14f @16 | 227×91 | (113, 47) | `Vector2(0.5, 1.5)` | 1·2·3 | Phanh sau cú lao (skid), nổ đất kèm vòng |
| `MHV-SLAM-L` | Nện đất lớn | `play` 14f @16 | 553×222 | (276, 117) | `Vector2(0.5, 6)` | 2·3 | Sóng rễ cuối Cuồng Nộ / Tia Hắc Tinh |
| `MHV-LAND` | Tiếp đất rất lớn | `play` 14f @16 | 966×387 | (483, 203) | `Vector2(0, 9.5)` | 3 | Bước Nhảy Hắc Tinh |
| `MHV-EBURST` | Nổ năng lượng | `play` 12f @16 | 266×300 | (133, 144) | `Vector2(0, -6)` | 2·3 | Mạch Năng Lượng Nổ, nổ ở đỉnh đầu (Mưa Gai, Lõi Hắc Tinh), hố đen sập |
| `MHV-NOVA` | Siêu Tân Tinh | `play` 16f @10 | 1041×879 | (540, 509) | `Vector2(-19.5, 69.5)` | 3 | Siêu Tân Tinh |
| `MHV-CHARGE` | Tụ năng lượng | `loop` 24f @12 L | 215×215 | (107, 107) | `Vector2(0.5, -0.5)` | 1·2·3 | Tia Thái Dương (mọi bản), Tia Hắc Tinh, Bào Tử Ngủ, chuyển giai đoạn |
| `MHV-HOLE` | Hố đen | `loop` 24f @10 L | 376×166 | (182, 84) | `Vector2(6, 1)` | 2·3 | Hố Đen Mầm, Hố Đen Hắc Tinh, Siêu Tân Tinh |
| `MHV-ORB` | Khối năng lượng đen | `loop` 25f @7,9577 L | 98×98 | (49, 49) | `Vector2(0, 0)` | 2·3 | Hạt đen bay tới chỗ mở hố |
| `MHV-ORB-S` | Khối năng lượng đen (đạn) | `loop` 25f @7,9577 L | 70×70 | (35, 35) | `Vector2(0, 0)` | 3 | Sao Băng Lõi |
| `MHV-SUN` | Thái dương / ngọc sáng | `loop` 25f @7,9577 L | 430×430 | (212, 212) | `Vector2(3, -3)` | 3 | Tia Hắc Tinh, Thái Dương Hắc Tinh |
| `MHV-AURA` | Hào quang cuồng nộ (2 lớp) | `back` 25f @7,9577 L · `front` 25f @7,9577 L | 248×300 | (124, 264) | `Vector2(0, 114)` | 2 | Linh Thú Cuồng Nộ |
| `MHV-ROAR` | Sóng gầm từ miệng | `play` 12f @16 | 445×335 | (222, 167) | `Vector2(0.5, -0.5)` | 2·3 | Khu Rừng Trỗi Dậy, chuyển GĐ3 |
| `MHV-LEAFFALL` | Lá rụng + nổ sáng | `play` 16f @12 | 363×390 | (186, 174) | `Vector2(-4.5, -21)` | 1 | Chuyển GĐ2 |
| `MHV-PULSE` | Nhịp sáng tinh thể | `loop` 8f @12,8 L | 83×83 | (41, 41) | `Vector2(0.5, -0.5)` | 3 | Trang trí (ngọc ngực, lõi) |
| `MHV-PILLAR` | Cột sáng chuyển giai đoạn | `play` 22f @10 | 527×600 | (263, 505) | `Vector2(0.5, 205)` | 2·3 | Chuyển GĐ2, GĐ3 (dùng bảng màu của GĐ mới) |
| `MHV-CLOUD` | Màn phấn sát đất | `loop` 32f @8 L | 145×85 | (72, 56) | `Vector2(0.5, 13.5)` | 1·2·3 | Phấn Hoa Mê Hoặc, vùng độc Độc Hoa |
| `MHV-TORNADO` | Lốc cỏ | `loop` 38f @12,0958 L | 175×238 | (82, 221) | `Vector2(5.5, 102)` | 2 | Lốc Cỏ |
| `MHV-LEAFSTORM` | Lốc lá quanh thân | `loop` 38f @12,0958 L | 366×361 | (184, 324) | `Vector2(-1, 143.5)` | 1·2·3 | Lá Phi Đao, Lá Hồi Chuyển, Bão Cánh Hoa |
| `MHV-STAR` | Sao rơi | `play` 28f @16 | 438×553 | (268, 460) | `Vector2(-49, 183.5)` | 2·3 | Mưa Gai Cổ Thụ, Lõi Hắc Tinh |
| `MHV-SLEEP` | Chữ Z bay | `loop` 20f @12 L | 67×94 | (13, 88) | `Vector2(20.5, 41)` | — | Trạng thái Ngủ (không theo giai đoạn) |
| `MHV-DUST` | Bụi khi lao | `loop` 12f @12 L | 119×48 | (88, 43) | `Vector2(-28.5, 19)` | 1·2·3 | Sừng Cổ Thụ, Bách Mộc, Xung Kích Hắc Tinh |
| `MHV-PROJ` | Đạn | `leaf_spin` 8f @16 L · `petal_spin` 8f @16 L · `seed_dir` 16f @0 · `spike_dir` 16f @0 | 54×54 | (27, 27) | `Vector2(0, 0)` | 1·2·3 | leaf_spin: Lá Phi Đao/Hồi Chuyển · petal_spin: Bão Cánh Hoa · seed_dir: Súng Máy Hạt, Hạt Ký Sinh · spike_dir: gai gỗ, gai rơi |
