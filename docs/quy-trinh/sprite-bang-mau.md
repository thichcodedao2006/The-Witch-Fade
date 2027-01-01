# Sprite bảng màu: cách làm và quy trình thêm sprite mới

Áp dụng cho sheet nhân vật, NPC và quái dạng pixel art (Sprite3D chia ô).
Công cụ nằm ở `tools/sprite_palette/`.

## 1. Vì sao cần

Sheet pixel art được nhập **không nén** (`compress/mode=0`). Nén kiểu VRAM sẽ làm nhòe nét và lem màu. Vì vậy mỗi điểm ảnh
chiếm đủ 4 byte trong bộ nhớ card đồ họa, dù phần lớn sheet chỉ là nền trong suốt:

```
VRAM của một sheet = rộng × cao × 4 byte
```

Ví dụ, sheet Trưởng làng (`NPC01_truong_lang`) có 16 × 36 ô, mỗi ô 160 × 160:

| | Kích thước | Định dạng | VRAM |
|---|---|---|---|
| Sheet gốc | 2560 × 5760 | RGBA, 4 byte/điểm | **56,3 MB** |
| Sheet bảng màu | 2688 × 2664 | 8-bit, 1 byte/điểm | **6,8 MB** (+ bảng màu 1 KB) |

Ở bản cũ, Mộc Thành có 18 loại NPC. Riêng sheet NPC đã chiếm khoảng 1,1 GB VRAM thật, tức 1.454 MB theo bảng F9. Bảng F9
hiện số lớn hơn VRAM thật khoảng 4/3 lần. Trên web, mức này đủ làm tab trình duyệt mất WebGL trên máy yếu.

**Những cách đã cân nhắc và bỏ:**
- Giảm nửa độ phân giải: mất chi tiết pixel art.
- Nén VRAM (ETC2/S3TC): lem màu ở viền, và VRAM vẫn còn khoảng gấp 4 lần cách bảng màu.
- Chỉ cắt viền trống: giảm được khoảng một nửa.

## 2. Cách làm

Mỗi sheet RGBA được đổi thành 3 thứ:

1. **Ảnh chỉ số 8-bit** (`spritesheets_idx/<tên>.png`): mỗi điểm ảnh lưu **số thứ tự màu** (0–255), không lưu màu.
   Số 0 nghĩa là trong suốt.
2. **Bảng màu** (`spritesheets_idx/palette.png`): ảnh 256 × số hàng. Mỗi hàng là một bộ màu, ví dụ boss mỗi giai đoạn một
   hàng. Ô 0 là trong suốt.
3. **Cắt viền trống đều hai bên** (`crop: symmetric`): mọi ô được thu về cùng một khung nhỏ nhất vừa đủ chứa mọi khung
   hình. Khung được cắt đều hai bên để **tâm ô không đổi**, nhờ đó vị trí đứng của nhân vật giữ nguyên. Kích thước cắt
   được ghi vào `layout.json`.

4. **Xếp lại lưới cho vừa 4.096 điểm** (khóa `grid` trong `layout.json`). Khoảng 1/4 điện thoại Android, kể cả Samsung
   A51, không nhận ảnh có cạnh lớn hơn 4.096: nhân vật thành ô đen hoặc biến mất. Sheet nào quá mức đó thì công cụ tự
   xếp lại số cột, số hàng. **Thứ tự khung không đổi**, nên giá trị `frame` trong animation giữ nguyên, chỉ `hframes`
   và `vframes` đổi. Một ảnh vẫn không chứa hết thì tách thành `<tên>.png` và `<tên>_2.png`.

Lúc vẽ, shader đọc số thứ tự ở ảnh chỉ số rồi tra màu thật trong bảng màu:

| Shader | Dùng cho |
|---|---|
| `assets/shaders/npc/sprite_palette_lit.gdshader` | NPC: nhận ánh sáng và bóng, quay mặt về camera, cắt alpha. Giống vật liệu mặc định của Sprite3D `shaded + billboard + alpha_cut`. |
| `assets/shaders/npc/sprite_palette_fade.gdshader` | Sprite không nhận sáng nhưng cần mờ dần theo `modulate.a`, vd. ong xung trận của ong chúa. |
| `assets/shaders/enemy/hit_flash_palette.gdshader` | Người chơi, quái, boss: như `hit_flash.gdshader` cũ, có thêm bước tra bảng màu. |

**Có mất màu không?**
- Sheet có ≤ 255 màu thì **không mất màu nào**. Kiểm điểm ảnh cho 18/18 NPC, 56/56 sheet người chơi và lợn rừng đều lệch
  0,000%.
- Sheet có > 255 màu thì giữ 255 màu xuất hiện nhiều nhất, các màu còn lại quy về màu gần nhất. Trường hợp này là boss Mộc
  Hươu, mỗi giai đoạn 976–1.284 màu, và lệch 0,17% điểm ảnh; ong chúa giai đoạn 2 có 3.478 màu, lệch 0,29%. Nhìn bằng
  mắt không thấy khác.

## 3. Thành phần

| File | Vai trò |
|---|---|
| `tools/sprite_palette/PaletteSheet.cs` | Đếm màu, dựng bảng màu, ghi ảnh chỉ số, cắt viền |
| `tools/sprite_palette/convert.ps1` | Chạy một hay nhiều file job (PowerShell 5.1, có sẵn trên Windows) |
| `tools/sprite_palette/jobs/*.json` | Danh sách sheet cần đổi: `npc.json`, `new_witch.json`, `boar.json`, `monsters.json` (sói, ong, dây leo, ong chúa), `wood_stag.json`… |
| `spritesheets_idx/layout.json` | Do công cụ sinh: sheet gốc, kích thước ô cũ và mới, vị trí cắt, đường dẫn bảng màu, số màu |
| `tools/sprite_palette/repoint_scenes.py` | Trỏ scene và animation từ sheet gốc sang sheet bảng màu, gắn vật liệu shader. Chạy lại lần hai không đổi gì. |
| `tools/sprite_palette/test_*.py` | Kiểm thử công cụ: `python -m unittest discover -s tools/sprite_palette` |
| `scripts/tests/sprite_grid_check.gd` | Code đọc khung hình (điểm phát chiêu, bảng màu theo giai đoạn, lính canh) vẫn đúng với lưới mới |
| `scripts/tests/texture_limit_check.gd` | Mọi ảnh trong gói điện thoại có cạnh ≤ 4.096 |
| `scripts/tests/palette_sheet_check.gd` | Dựng lại màu từ ảnh chỉ số + bảng màu rồi so với sheet gốc (30 khung mỗi sheet) |
| `tools/sprite_palette/build_stag_v3_animations.py` | Riêng boss: dựng `wood_stag_v3_phase*_animations.tres` từ bản v2 |

## 4. Quy trình thêm sprite mới

Ví dụ: thêm NPC `NPC23_ten_moi`.

**Bước 1: Xuất sheet gốc như bình thường** vào `assets/characters/<...>/NPC23_ten_moi/spritesheets/`. Đây là **bản gốc để
sửa về sau**: giữ lại trong repo, đừng xóa. Kiểm tra theo các nguyên tắc ở mục 5.

**Bước 2: Thêm một mục vào file job.** NPC thì dùng `tools/sprite_palette/jobs/npc.json`. Nhóm mới thì tạo file job mới.

```json
{
 "palette": "res://assets/characters/npc_v1/NPC23_ten_moi/spritesheets_idx/palette.png",
 "rows": 1,
 "layout": "res://assets/characters/npc_v1/NPC23_ten_moi/spritesheets_idx/layout.json",
 "sheets": [
  {
   "src": "res://assets/characters/npc_v1/NPC23_ten_moi/spritesheets/ten_moi_spritesheet.png",
   "dst": "res://assets/characters/npc_v1/NPC23_ten_moi/spritesheets_idx/ten_moi_spritesheet.png",
   "cell": 160,
   "row": 0,
   "crop": "symmetric"
  }
 ]
}
```

- Một nhân vật có nhiều sheet (người chơi có 56 sheet) thì liệt kê hết trong cùng một mục, dùng chung một bảng màu.
- Nhiều bộ màu (ví dụ các giai đoạn của boss) thì đặt `rows` > 1, và cho mỗi sheet `row` của nó.
- Sheet quá lớn phải tách hai ảnh thì mặc định tách ở giữa sheet. Nếu chỗ đó cắt ngang một animation, `repoint_scenes.py`
  sẽ báo lỗi; khi đó thêm `"split": <khung đầu của ảnh thứ hai>` vào sheet trong file job (xem lính canh trong `npc.json`).

**Bước 3: Chạy công cụ đổi.** Tạo trước thư mục `spritesheets_idx/` nếu chưa có.

```powershell
powershell -ExecutionPolicy Bypass -File tools/sprite_palette/convert.ps1 -Job tools/sprite_palette/jobs/npc.json
```

**Bước 4: Cho Godot nhập ảnh mới.** Bước này sinh `.import` và uid; không tự viết các file đó bằng tay.

```powershell
& "D:\Tools\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import
```

Mở file `.import` của ảnh chỉ số và bảng màu để chắc chắn: `compress/mode=0` (không nén) và `mipmaps/generate=false`.

**Bước 5: Kiểm điểm ảnh.** Kết quả phải là `RESULT fails=0`, lệch 0,000% nếu sheet ≤ 255 màu.

```powershell
& "D:\Tools\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://scripts/tests/palette_sheet_check.gd -- res://assets/characters/npc_v1/NPC23_ten_moi/spritesheets_idx/layout.json
```

**Bước 6: Trỏ scene và animation sang sheet mới.** NPC dùng `--shader lit`; nhân vật hay quái có nháy khi trúng đòn dùng
`--shader hit_flash`; sprite không nhận sáng mà cần mờ dần dùng `--shader fade`. Liệt kê **đúng** các file cần đổi: scene và file `*_animations.tres` có track `texture`.

```powershell
python tools/sprite_palette/repoint_scenes.py assets/characters/npc_v1/NPC23_ten_moi/spritesheets_idx/layout.json --shader lit scenes/npc/moc/ten_moi.tscn assets/characters/npc_v1/NPC23_ten_moi/animations/ten_moi_animations.tres
```

**Bước 7: Cập nhật danh sách file của bản web và kiểm tra.**

```powershell
python tools/web_export/sync_web_preset.py
```

Lệnh này tự thêm sheet bảng màu và bỏ sheet gốc khỏi bản web, vì game không còn dùng sheet gốc.

**Bước 8: Xem tận mắt trong game:** nhân vật đứng ngoài nắng, trong bóng râm, lúc đi, lúc đánh. So với ảnh trong editor
khi còn dùng sheet gốc.

**Bước 9: Commit cả hai thứ:** sheet gốc, và toàn bộ `spritesheets_idx/` (ảnh chỉ số, `palette.png`, `layout.json`,
các file `.import`), cùng với file job, scene và animation đã đổi.

### Sửa một sprite đã có

1. Sửa **sheet gốc** trong `spritesheets/`, không sửa ảnh trong `spritesheets_idx/`.
2. Chạy lại bước 3, 4, 5. Chạy lại cả bước 6 khi đổi tên file, thêm sheet, hoặc khi `grid` trong `layout.json` thay đổi
   (khung cắt to nhỏ khác đi thì lưới có thể khác). Chạy thừa cũng không sao.
3. **Quên chạy công cụ thì game vẫn hiện hình cũ**, vì game chỉ đọc `spritesheets_idx/`.

## 5. Nguyên tắc cho người vẽ và người lắp sprite

1. **Tối đa 255 màu cho mỗi bảng màu.** Bảng màu tính chung cho mọi sheet cùng hàng. NPC hiện có 40–76 màu, cả 56 sheet
   người chơi gộp lại có 115 màu. Quá 255 màu thì công cụ vẫn chạy nhưng rút bớt màu. Hiệu ứng phát sáng hay gradient
   mượt thì không nên dùng cách này.
2. **Alpha dứt khoát.** Điểm có alpha < 128 bị coi là trong suốt, ≥ 128 là đặc hoàn toàn. Viền khử răng cưa nửa trong suốt
   sẽ thành viền cứng.
3. **Lưới ô cố định**, mọi ô cùng kích thước (`cell`), nền trong suốt.
4. **Nhân vật đặt cân giữa ô** như sheet hiện có. Cắt đều hai bên giữ tâm ô, nên chân nhân vật không bị lệch.
5. **Không dùng kích thước ảnh, số cột hay số hàng** của sheet để tính vị trí hoặc tính "đang ở khung thứ mấy của hướng này"
   trong code: lưới có thể được xếp lại. Boss Mộc Hươu lấy khung hiện tại trừ khung đầu của animation (`_frame_in_pose()`). Sau khi cắt, ảnh nhỏ hơn ô gốc. Code cần vị trí chân thì tính
   từ tâm ô gốc, xem `skill_instance.gd` và `summon_circle_step.gd`, nơi trước đây vòng triệu hồi bị lệch 0,33 m vì lý do này.
6. **Không bật lọc, mipmap hay nén VRAM** cho ảnh chỉ số và bảng màu. Lọc trộn các *số thứ tự* với nhau, ra màu rác.
7. **Đổi màu theo biến thể** (ví dụ cùng một con quái, màu khác) thì thêm một hàng vào bảng màu và đặt `palette_row`.
   Đừng nhân bản sheet.
8. **`modulate` vẫn dùng được.** Shader đã nhân màu đỉnh như Sprite3D. Shader mới cho sprite bảng màu (tan biến, viền
   sáng...) phải tra bảng màu trước, rồi mới xử lý màu.
9. **Không đáng làm** cho ảnh nhỏ (dưới khoảng 1 MB VRAM), ảnh giao diện, hay ảnh nhiều màu (ảnh vẽ tay, ảnh nền).

## 6. Kiểm tra nhanh trước khi mở PR

- [ ] Sheet gốc nằm trong `spritesheets/`; bản đổi nằm trong `spritesheets_idx/` (ảnh, `palette.png`, `layout.json`, `.import`).
- [ ] `palette_sheet_check.gd` báo `RESULT fails=0`.
- [ ] Scene hoặc animation trỏ vào `spritesheets_idx/`; NPC có `material_override` là `sprite_palette_lit`.
- [ ] `python tools/web_export/sync_web_preset.py --check` báo thiếu 0.
- [ ] Đã xem trong game ở nắng và bóng râm.
