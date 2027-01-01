# Xuất bản web: kiểm thử trước khi xuất và quy trình xuất

Áp dụng cho bản web trên itch.io. Một file zip chứa **hai gói**: `index.*` cho máy tính và `mobile.*` cho điện thoại. Trang tự
chọn gói theo máy, người chơi chỉ tải một gói.

Công cụ nằm ở `tools/web_export/`. Lệnh dưới đây viết cho PowerShell, chạy ở thư mục gốc của dự án.

**Tóm tắt các bước:** [chuẩn bị](#1-chuẩn-bị) → [kiểm thử](#2-kiểm-thử-trước-khi-xuất) → [xuất](#3-xuất-hai-gói) →
[chạy thử](#4-chạy-thử-bản-vừa-xuất) → [thử trên điện thoại thật](#5-thử-trên-điện-thoại-thật) →
[đóng zip và tải lên](#6-đóng-zip-và-tải-lên-itchio).

## 1. Chuẩn bị

| Cần có | Ghi chú |
|---|---|
| Godot 4.7.2 | Dùng file `..._console.exe` để thấy lỗi in ra |
| Mẫu xuất web (export templates) đúng bản 4.7.2 | Gói điện thoại dùng mẫu **không đa luồng** (nothreads) |
| Python 3 và Node.js | Đã chạy với Python 3.13, Node 24. Không cần cài thêm thư viện |
| `adb` và một điện thoại Android | Chỉ cần cho bước 5. Máy chuẩn của dự án là Samsung A51 |

Khai báo một lần cho cả buổi làm, sửa hai đường dẫn theo máy của bạn:

```powershell
$godot = "D:\Tools\Godot_v4.7.2-stable_win64_console.exe"
$build = "D:\Workspace\Export\web\Build_v30"
```

Vừa kéo code mới về, hoặc vừa thêm ảnh, âm thanh, scene thì nhập lại tài nguyên trước:

```powershell
& $godot --headless --path . --import
```

**Vừa đổi gì thì phải làm thêm việc đó:**

| Vừa đổi | Việc phải làm |
|---|---|
| Thêm sprite nhân vật, NPC, quái | Đổi sang sheet bảng màu, xem [sprite-bang-mau.md](sprite-bang-mau.md) |
| Đèn hoặc khối dựng trong `beehive_interior.tscn` | Chạy lại `tools/mesh_bake/bake_hive_light.gd` |
| Mô hình cây, tán lá | Chạy lại `tools/mesh_bake/pick_visible_leaves.gd` |
| Thêm hiệu ứng, vật liệu, shader | Chơi thử khu đó qua `serve.py` ở bước 4 để ghi vào `shaders.json.gz` |
| Thêm script, scene, tài nguyên | Không phải làm gì, lệnh xuất tự cập nhật danh sách file |

## 2. Kiểm thử trước khi xuất

### 2.1. Các tiêu chí

Đạt hết bảng này rồi mới xuất. Cột **Bài kiểm thử** ghi tên file trong `scripts/tests/`, trừ khi ghi khác.
Dấu ⌂ là bài hiện chỉ có ở máy đã viết ra nó, xem [mục 2.3](#23-bài-kiểm-thử-nào-có-trong-repo).

| Tiêu chí | Mức đạt | Bài kiểm thử |
|---|---|---|
| Preset đủ file | Thiếu 0 | `sync_web_preset.py --check`, `web_model_deps_check` |
| Map không mất vật, cổng, đường dẫn | Đạt hết | `map_integrity_check`, `forest_gate_check`, `moc_linh_region_check` |
| Mọi ảnh vừa điện thoại | Cạnh ≤ 4.096 điểm | `texture_limit_check` ⌂, `palette_sheet_check` |
| Chữ không bị ô vuông | Mọi ký hiệu có trong phông | `ui_glyph_check` ⌂ |
| Nút cảm ứng | Đi, đánh, ngắm, hủy chiêu, mở bảng | `touch_controls_check` |
| Hướng dẫn đúng cách chơi | Cảm ứng không nhắc phím; bản máy tính ghi đúng phím | `touch_guide_check` ⌂ |
| Tiếng ra loa trên bản một luồng | Mọi tiếng ngắn đều phát | `mobile_audio_check` ⌂ và nghe trên máy thật |
| Vẫn có bóng nắng ở cả hai gói | Được hạ chất lượng, **không được tắt** | `web_graphics_check`, `mobile_web_check` ⌂ |
| Boss không kẹt chuyển giai đoạn | Ong chúa và Mộc Hươu, ở mọi thời điểm tụt máu | `boss_phase_race_check` ⌂ |
| Hiệu ứng không tự tạo vật liệu mới mỗi lần | Shader được giữ lại | `material_bank_check` ⌂, `one_shot_effect_check` ⌂, `queen_spike_check` ⌂ |
| Màn hình nạp chờ dịch shader | Không dịch giữa lúc chơi | `web_shader_wait_check`, `web_loading_screen_check`, `shader_prewarm_check` ⌂ |
| Công cụ xuất | Đạt hết | Các file `test_*.py` và `*.test.js` trong `tools/` |

### 2.2. Cách chạy

Preset có thiếu file không:

```powershell
python tools/web_export/sync_web_preset.py --check
```

Các bài Godot, mỗi bài in `đạt` hoặc `HỎNG`, cả bộ mất khoảng 13 phút:

```powershell
Get-ChildItem scripts\tests\*_check.gd | ForEach-Object {
  $out = cmd /c "`"$godot`" --headless --path . -s res://scripts/tests/$($_.Name) <nul 2>&1"
  $ok = ($out -match 'RESULT fails=0|_check: OK|SlidingPuzzleBoard: OK|^--- 0 ') -and -not ($out -match '^FAIL|SCRIPT ERROR|Parse Error')
  '{0,-32} {1}' -f $_.BaseName, $(if ($ok) { 'đạt' } else { 'HỎNG' })
}
```

Các bài của công cụ xuất:

```powershell
Push-Location tools\web_export; python -m unittest discover -p "test_*.py"; Get-ChildItem *.test.js | ForEach-Object { node --test $_.Name }; Pop-Location
```

**Đọc kết quả cho đúng:**
- Đừng dựa vào mã thoát của Godot. Dự án này hay sập **lúc thoát** (mã 139) dù bài đã đạt, nên phải đọc dòng `RESULT fails=0`.
- Bốn bài `game_settings`, `twf_settings`, `sliding_puzzle_board`, `quest_report` không in `RESULT` mà in `OK` hoặc `0 lỗi`.
- Bài đo thời gian (tính bằng µs) dễ lệch khi máy đang bận. Hỏng thì chạy lại riêng bài đó trước khi kết luận.

### 2.3. Bài kiểm thử nào có trong repo

Tính tới 31/12/2026, nhóm chọn **không commit** các file kiểm thử viết trong đợt port mobile (xem PR 99). Vì vậy, máy mới tải
repo về thì:
- **Không có** các bài đánh dấu ⌂. Muốn chạy thì xin từ máy đã viết ra chúng.
- **Ba bài báo hỏng dù game đúng**, vì bản trong repo cũ hơn code: `distance_sleep_check`, `wood_stag_v3_check` và
  `tools/web_export/shader_warm.test.js` (hỏng 2 trên 16 mục).

## 3. Xuất hai gói

```powershell
python tools/web_export/build_web.py $build --mobile --godot $godot
```

Lệnh này mất vài phút và tự làm hết các việc sau:

1. Cập nhật danh sách file của hai preset `Web` và `Web Mobile` (`sync_web_preset.py`). `export_presets.cfg` đổi thì commit lại.
2. Xuất hai gói bằng Godot.
3. Nén lại từng gói. Gói điện thoại còn thu nhỏ một nửa các ảnh hiệu ứng lớn ghi trong `mobile_half.txt`.
4. Vá phần tiếng, đọc chuỗi và giữ nhịp khung hình của gói điện thoại, rồi ghép thành một trang tự chọn gói.

**Kiểm ba con số nó in ra ở cuối:**

| | Giới hạn của itch.io | Bản v29 |
|---|---|---|
| `index.pck` | 200 MB mỗi file | 187,6 MB |
| `mobile.pck` | 200 MB mỗi file | 179,0 MB |
| Cả thư mục sau khi giải nén | 500 MB | 445,9 MB |

Từ 190 MB trở lên là công cụ báo sát giới hạn. Khi đó tìm ảnh hoặc nhạc mới thêm: nhạc dài để 80–160 kbps là đủ, sprite thì
đổi sang bảng màu.

## 4. Chạy thử bản vừa xuất

Mở file `index.html` trực tiếp thì game không chạy, phải qua máy chủ thử:

```powershell
python tools/web_export/serve.py $build
```

| Địa chỉ | Để thử |
|---|---|
| `http://127.0.0.1:8060/index.html` | Trang tự chọn gói theo máy |
| `http://127.0.0.1:8060/index.html?ban=mobile` | Ép dùng gói điện thoại trên máy tính |
| `http://127.0.0.1:8060/index.html?ban=pc` | Ép dùng gói máy tính |

**Việc phải làm ở bước này:**
1. Vào từng khu, **đánh thật** chứ không chỉ đi ngang: Mộc Quốc, rừng, hang ong và ong chúa, hang người giữ lễ, Mộc Hươu đủ 3 giai
   đoạn. Làm với cả hai gói.
2. Bật Console của Chrome (F12), không được có `SCRIPT ERROR`.
3. Nhìn cửa sổ `serve.py`. Nó in `Ghi vào shaders.json.gz` khi gặp shader hoặc hiệu ứng chưa có trong danh sách. Lần xuất sau
   sẽ dịch trước chúng ở màn hình nạp, đỡ khựng giữa trận.
4. Nếu có ghi thêm thì chép danh sách mới vào bản vừa xuất, rồi commit file đó:

```powershell
Copy-Item tools\web_export\shaders.json.gz $build -Force
```

Gói máy tính phải giữ 58–60 FPS ở mọi khu, kể cả trận boss.

## 5. Thử trên điện thoại thật

Đừng bỏ bước này. Chrome giả lập điện thoại **không** phát hiện được: tiếng bị câm, không lên toàn màn hình, ảnh quá lớn thành
đen, máy nóng rồi tụt FPS.

Bật "Gỡ lỗi USB" trên điện thoại, cắm cáp, để `serve.py` chạy rồi:

```powershell
adb reverse tcp:8060 tcp:8060
```

Mở Chrome trên điện thoại, vào `http://localhost:8060/index.html`. Xem Console của điện thoại ở `chrome://inspect` trên máy tính.

**Danh sách kiểm bằng mắt và tai:**
- [ ] Cầm dọc hiện lời nhắc xoay máy. Chạm vào thì lên toàn màn hình, hết thanh địa chỉ và nút điều hướng.
- [ ] Trò chơi mới: hướng dẫn đủ 11 bước, chỉ đúng nút cảm ứng, không nhắc phím hay chuột.
- [ ] Không con quái, NPC nào thành mảng đen hoặc biến mất.
- [ ] Nghe được cả nhạc, đòn đánh thường, chiêu, tiếng của boss. Không rè, không ngắt.
- [ ] Mở được Sổ, bản đồ, Cài đặt và đóng lại được, không kẹt nút.
- [ ] Đánh hết một trận boss không sập trang.

**Mốc trên Samsung A51** (Exynos 9611, RAM 8 GB, Android 13, đo ngày 31/12/2026):

| Tình huống | Mốc | Bản v29 |
|---|---|---|
| Đứng yên, đi lại ở mọi khu | **Bắt buộc ≥ 20** | 23–30 |
| Vừa chạy vừa đánh liên tục | Chấp nhận dưới 20, vì CPU của A51 yếu | Rừng 21–23, Mộc Thành 19, ong chúa 18, xóm giao thương 17 |
| Đánh cả đàn quái ngoài trời | Như trên | Rừng 16–19, Mộc Quốc 12–16 |
| Nạp khu | Không chậm hơn hẳn cột bên | Rừng 31–38 giây, hang ong 24–26, Mộc Quốc 53 |

Máy dòng cao hơn có thể mượt hơn, nhưng bản điện thoại đang khóa trần 30 FPS và dùng chung một mức đồ họa cho mọi máy. Chưa đo
trên máy nào khác ngoài A51.

**Đo FPS sao cho tin được:**
- Để máy nguội dưới 40 °C rồi mới đo, mỗi lượt không quá 2 phút. A51 lên 50 °C là tự giảm tốc, có chỗ từ 27 tụt còn 15–19 FPS.
- Đóng hết thẻ Chrome khác. Hai thẻ game chạy chồng nhau cho số sai hoàn toàn.
- So hai cách làm thì đo xen kẽ A, B, A, B trong cùng một lượt, đừng so số của hai buổi khác nhau.
- Đo cả lúc đánh nhau, tối thiểu 15 giây. Số đo lúc đứng yên luôn đẹp hơn thực tế.
- Không để công cụ đo làm hộ việc của game, ví dụ tự bật toàn màn hình. Lỗi thiếu toàn màn hình từng bị giấu đi vì vậy.

## 6. Đóng zip và tải lên itch.io

`index.html` phải nằm ngay ở gốc file zip, không nằm trong thư mục con:

```powershell
Compress-Archive -Path "$build\*" -DestinationPath "$build.zip"
```

Giải nén chính file zip đó ra một thư mục khác, chạy `serve.py` với thư mục vừa giải nén, vào được game ở cả hai gói rồi mới tải lên.

**Cài đặt trên itch.io:**
- [ ] Đánh dấu "This file will be played in the browser".
- [ ] Bật "SharedArrayBuffer support". Thiếu mục này thì gói máy tính không chạy.
- [ ] Bật "Mobile friendly", chọn hướng ngang.
- [ ] Để trang riêng tư, mở thử bằng máy tính và điện thoại, xong mới công khai.

**Chưa kiểm chứng:** bản hai gói chưa được thử trên trang itch.io thật, và chưa thử trên iPhone. Ở đó cần xem kỹ nhất phần lên
toàn màn hình, vì game nằm trong khung của itch và Safari trên iPhone có thể không cho phép.

## 7. Sau khi xuất

- Commit `export_presets.cfg` và `tools/web_export/shaders.json.gz` nếu hai file này đổi, để bản đã đăng có code tương ứng.
- Ghi vào PR: tên bản, dung lượng hai gói, FPS từng khu, phần nào chưa kiểm.

## 8. Lỗi hay gặp

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| Vào game báo thiếu tài nguyên | Preset thiếu file | Chạy `sync_web_preset.py`, xuất lại |
| Quái, NPC thành ô đen hoặc biến mất trên điện thoại | Ảnh có cạnh trên 4.096 điểm | Đổi sang sheet bảng màu, công cụ tự xếp lại lưới |
| Vật bị trong suốt hoặc mất hẳn trên điện thoại, máy tính vẫn đúng | GPU Mali không dịch được cú pháp shader, ví dụ mảng `vec3[3](...)` | Viết lại đoạn đó không dùng mảng khởi tạo |
| Chữ có ô vuông trên web, máy tính vẫn đúng | Ký hiệu không có trong phông. Windows tự mượn phông khác, web thì không | Đổi ký hiệu, hoặc vẽ bằng hình |
| Tiếng ngắn bị câm trên điện thoại | Tạo bus bằng `AudioServer.add_bus()` | Dùng `AudioServer.bus_count += 1` |
| Khựng mỗi lần tung chiêu | Hiệu ứng tạo vật liệu mới bằng code, Godot xóa rồi dựng lại shader | Lấy vật liệu qua `MaterialBank`, vật dùng nhiều thì qua `PoolManager` |
| Khựng ở lần đầu gặp một hiệu ứng | Shader chưa có trong danh sách | Chơi thử khu đó qua `serve.py`, xem bước 4 |
| Trang trắng, báo thiếu Cross Origin Isolation | Máy chủ không gửi header COOP/COEP | Dùng `serve.py`; trên itch.io bật "SharedArrayBuffer support" |
| Godot không xuất được gói điện thoại | Thiếu mẫu xuất không đa luồng | Cài lại export templates đúng bản Godot |
| Sửa rồi mà trình duyệt vẫn chạy bản cũ | Bộ nhớ đệm của trang trước | Đổi cổng của `serve.py`, hoặc mở thẻ ẩn danh |
