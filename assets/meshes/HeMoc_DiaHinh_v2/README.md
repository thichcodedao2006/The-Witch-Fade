# Hệ Mộc – Địa hình pixel v2 (cỏ · đất · đá · đồi bo cong)

Bộ khối địa hình mới cho GridMap, vẽ lại theo phong cách pixel art giống ảnh tham khảo:
mỗi ô **128 × 128 px**, cỏ có búi lá và hoa nhỏ, đất có sỏi và vết nứt, đường đá cuội bo tròn.
Tất cả chuyển tiếp giữa các vùng đều **bo cong** (mép cỏ lượn múi tròn, góc lồi/góc lõm tròn, đầu cụt nửa hình tròn).
**Màu (v4 – theo ảnh đường lát gạch tham khảo):** cỏ ô liu ngả vàng ấm, gạch nâu be, đá xám nâu, ánh sáng ấm.
Mọi pixel thuộc bảng màu trong `Previews/00_BangMau_v4.png`, sắc trung gian bằng dither xen kẽ 2 màu:
- Cỏ `#2E301A` `#4E532D` `#656B22` `#7E852E` `#889843` `#9FA64B` `#C2C46E` (cỏ có nắng chủ yếu `#7E852E`–`#889843`, cỏ tối `#4E532D`–`#656B22`)
- Gạch `#7A583A` (mạch vữa) `#987656` `#B2916F` `#BF9E7C` · Cát / lối đất `#876547` `#A48261` `#C9A47C` `#DDBB95` `#EED6B0`
- Đất sẫm `#3A2A1F` `#533F30` `#735133` · Đá xám nâu `#3E3732` `#584942` `#6C5F58` `#8A7D72` `#A99C8E` `#C9BFB2` · Hoa `#C9523A` `#E89A7A`

## Cài đặt (Godot 4.3+)
1. Chép **cả thư mục `HeMoc_DiaHinh_v2`** vào gốc project → `res://HeMoc_DiaHinh_v2/` (MeshLibrary trỏ texture theo đường dẫn này).
2. GridMap → Mesh Library = `HeMoc_DiaHinh_v2.meshlib`, **Cell Size = (2, 2, 2)** – giống thư viện cũ (sàn ở mặt trên ô, khối vách cao 2 m).
3. Mở `Demo_DiaHinh.tscn` để xem bản đồ mẫu.
Thư viện cũ `forest_library.meshlib` không bị thay đổi – có thể dùng song song.

## Thư mục
```
HeMoc_DiaHinh_v2/
├── HeMoc_DiaHinh_v2.meshlib     289 khối, có ảnh xem trước + va chạm
├── Textures/
│   ├── Nen/                      13 nền làng: 3 cỏ, 2 cỏ tối, 3 đất (lối cát, đất sỏi, luống cày), 2 đường gạch, 2 đá cuội, 1 đá phiến
│   ├── Nen_SaMac/                5 nền sa mạc: cát, cát gợn sóng, cát sỏi, đất nứt khô, cát tối
│   ├── ChuyenTiep_Co_Dat/        47 ô cỏ ↔ lối cát (dùng cả cho mép cỏ ↔ sa mạc)
│   ├── ChuyenTiep_Co_Gach/       47 ô cỏ ↔ đường lát gạch (mới)
│   ├── ChuyenTiep_Co_DuongDa/    47 ô cỏ ↔ đường đá cuội
│   ├── ChuyenTiep_CoToi_Co/      47 ô cỏ tối ↔ cỏ (mảng cỏ dưới tán cây)
│   ├── ChuyenTiep_CoToi_Cat/     47 ô cỏ tối ↔ cát (ốc đảo)
│   └── Vach/                     mặt vách: đồi cỏ (tầng trên / dưới), đồi đá cát sa mạc
├── Scripts/hemoc_autotile.gd     tự chọn đúng khối khi tô lối đi / đồi bằng code
├── Demo_DiaHinh.tscn             bản đồ mẫu 28 × 15 ô: làng cỏ (trái) + sa mạc (phải)
├── TileSheet/                    atlas PNG + bảng toạ độ JSON (dùng cho TileMap 2D nếu cần)
├── Previews/                     ảnh bản đồ mẫu + bảng tra toàn bộ texture
└── Tools/                        script dựng lại thư viện, bản đồ mẫu; Python/ = bộ sinh texture
```

## Các khối trong MeshLibrary
| Nhóm | Tên khối | Số lượng |
| --- | --- | --- |
| Nền làng | `San_Co_01`, `San_Co_02_Hoa`, `San_Co_03_CoBaLa`, `San_Co_04_Toi`, `San_Co_05_ToiHoa`, `San_Dat_01` (lối cát), `San_Dat_02_SoiDa`, `San_Dat_03_LuongCay`, `San_DuongGach_01`, `San_DuongGach_02_Mon`, `San_DuongDa_01_CuoiSang`, `San_DuongDa_02_CuoiXam`, `San_DaPhien_01` | 13 |
| Nền sa mạc | `San_Cat_01`, `San_Cat_02_GonSong`, `San_Cat_03_SoiDa`, `San_Cat_04_NutKho`, `San_Cat_05_Toi` | 5 |
| Cỏ ↔ lối cát | `San_CoDat_…` | 47 |
| Cỏ ↔ đường lát gạch | `San_CoGach_…` | 47 |
| Cỏ ↔ đường đá | `San_CoDa_…` | 47 |
| Cỏ tối ↔ cỏ | `San_CoToiCo_…` | 47 |
| Cỏ tối ↔ cát (ốc đảo) | `San_CoToiCat_…` | 47 |
| Đồi cỏ, vách có viền cỏ | `VachTren_Canh_N/E/S/W`, `VachTren_GocLoi_…`, `VachTren_GocLom_…` | 12 |
| Đồi cỏ, tầng dưới | `VachDuoi_…` | 12 |
| Đồi đá cát (sa mạc), mặt trên cát | `VachCat_Canh_…`, `VachCat_GocLoi_…`, `VachCat_GocLom_…` | 12 |

**Cách đọc tên ô chuyển tiếp:** chữ sau tiền tố là các cạnh giáp cỏ (N bắc, E đông, S nam, W tây; `O` = không cạnh nào),
`_L…` là các góc lõm có cỏ. Ví dụ `San_CoDat_NW` = lối đất có cỏ ở cạnh bắc và tây (góc lồi bo tròn);
`San_CoDat_O_LNE-SW` = lối đất giữa vùng, cỏ lấn vào ở góc đông-bắc và tây-nam.
Mọi hướng đã vẽ sẵn → **không cần xoay khối** (xoay sẽ làm búi cỏ nằm ngang).

**Đồi bo cong:** `GocLoi` (góc lồi) đặt ở ô đồi; `GocLom` (góc lõm) đặt ở **ô thấp** nằm giữa hai cạnh đồi, cùng tầng với đồi.
Đồi cần rộng tối thiểu 2 ô. Mặt trên khối đồi là `San_Co_01` → phần giữa đồi tô bằng `San_Co_01` cho đồng màu.

## Tô tự động bằng code
```gdscript
var path_cells := [Vector2i(8, 7), Vector2i(8, 8), Vector2i(9, 7)]        # các ô lối đi (x, z)
HemocAutotile.paint_path($GridMap, path_cells, "CoDat", 0)                 # cỏ ↔ đất, tầng 0
HemocAutotile.paint_path($GridMap, plaza_cells, "CoDa", 0, path_cells)     # đường đá nối liền lối đất
HemocAutotile.paint_path($GridMap, road_cells, "CoGach", 0, path_cells)     # đường lát gạch
HemocAutotile.paint_hill($GridMap, hill_cells, 1)                          # đồi cỏ ở tầng 1
HemocAutotile.paint_hill($GridMap, mesa_cells, 1, "Cat", "San_Cat_01")      # đồi đá cát sa mạc
HemocAutotile.paint_path($GridMap, sand_cells_quanh_oc_dao, "CoToiCat", 0, cac_o_cat_khac)  # ốc đảo cỏ tối
HemocAutotile.paint_path($GridMap, o_co_sang_canh_co_toi, "CoToiCo", 0, cac_o_khac)        # mảng cỏ tối trong cỏ
```
Script tự chọn đúng 1 trong 47 ô chuyển tiếp theo 8 ô xung quanh, và đúng khối vách / góc lồi / góc lõm cho đồi.
Có thể chạy trong một script `@tool` hoặc một EditorScript để vẽ bản đồ ngay trong editor.

## Ghi chú
- Texture lọc **Nearest** (giữ nét pixel), không phản chiếu, mặt hiển thị hai phía.
- Với bộ chuyển tiếp, ô được tô là vùng *bên dưới* (lối cát, cát, cỏ sáng), vùng *phủ lên* (cỏ, cỏ tối) là các ô còn lại.
- Ô `San_Cat_04_NutKho` và `San_Dat_03_LuongCay` không có bộ chuyển tiếp riêng – nên đặt thành khối vuông hoặc viền bằng cát thường.
- Ảnh xem trước dựng với ánh sáng ấm, nhẹ (sun 0,34 màu #FFEDCC, ambient 0,35 màu #EBDBC2) để gần đúng màu texture; trong game nên dùng ánh sáng tương tự để cỏ không bị chói.
- Muốn thêm biến thể cỏ hoặc đổi bán kính bo, sửa trong Tools và chạy lại:
  `godot --headless --path <project> --script res://HeMoc_DiaHinh_v2/Tools/build_lib.gd`
  (ảnh xem trước cần chạy có màn hình: thêm `-- --previews`).
