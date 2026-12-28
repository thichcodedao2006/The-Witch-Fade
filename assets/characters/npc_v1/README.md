# NPC làng Mộc Thành – bản v6 (`assets/characters/npc_v1`)

Bản vẽ lại toàn bộ 24 NPC theo phong cách của nhân vật chính mới (`new_witch`): dựng khối 3D rồi đổ bóng 4 sắc độ, viền chọn lọc, cùng đèn và góc camera. Cấu trúc thư mục và cách đặt tên **giống hệt** `assets/characters/npc` (bản cũ vẫn giữ nguyên, không bị thay đổi), nên chỉ cần đổi đường dẫn `npc/` → `npc_v1/` là dùng được.

## 1. Cấu trúc

```
assets/characters/npc_v1/
├── README.md
├── portrait_order.json            thứ tự biểu cảm trong sheet chân dung
├── props/                         đạo cụ môi trường đi kèm (xe hàng đổ, nồi sáp) – bản v6
│   ├── noi_sap_sheet.png
│   ├── xe_hang_do_sheet.png
│   └── props.json
└── NPCxx_<ten>/
    ├── spritesheets/   <ten>_spritesheet.png   (MỘT sheet chung chứa toàn bộ anim, 8 hướng)
    │                   <ten>_spritesheet.json  (mã, tên, tuổi, chiều cao, bố cục: first_frame, frames, fps, loop)
    ├── animations/     <ten>_animations.tres   (AnimationLibrary cho AnimationPlayer)
    └── dialog_portraits/
                        <ten>_<bieu_cam>.png    (11 biểu cảm, 256×256, giống new_witch)
                        <ten>_portraits_sheet.png (11 biểu cảm ghép ngang, 2816×256)
```

Khác bản cũ:

| | `npc` (cũ) | `npc_v1` (v6) |
|---|---|---|
| Ô khung | 128×128, chân y = 106 | **160×160, chân y = 136** |
| Bố cục sheet | 8 cột, mỗi hàng = 1 anim × 1 hướng | **16 cột, khung đánh số liên tục**; mỗi anim × hướng là một dải liên tục bắt đầu ở `first_frame[hướng]` trong json (sheet lớn nhất 2560×7840, dưới giới hạn 16384) |
| `pixel_size` / `offset` | 0.0235 / (0, 42) | **0.0182 / (0, 56)** – tỉ lệ thật 1:1 theo mét, thấp hơn cửa nhà 2,35 m |
| Chân dung | 128×128 | **256×256** (nền trơn xanh ngọc, cùng cách dựng với `new_witch`) |

Mỗi animation trong `.tres` đã có sẵn track `Sprite3D:texture`, `hframes`, `vframes`, `frame`, **`offset` và `pixel_size`**, nên NPC dùng `npc_base.tscn` hiện tại (đang để 0.0235 / (0,42) cho bản cũ) vẫn hiển thị đúng tỉ lệ ngay khi phát anim, không cần sửa scene. NPC bản cũ và bản v6 có thể đứng chung một map.

## 2. Danh sách NPC

| Mã | Thư mục | NPC | Tuổi | Cao (cm) | Cao (px, ô 160) | Số anim | vframes |
|---|---|---|---|---|---|---|---|
| NPC01 | `NPC01_truong_lang` | Trưởng làng Giao Thương | ~60 | 160 | 78 | 12 | 36 |
| NPC02 | `NPC02_chu_thanh` | Chủ thành | ~45 | 181 | 99 | 12 | 38 |
| NPC03 | `NPC03_linh_canh_gia` | Lính canh cổng (già) | ~55 | 172 | 117 | 15 | 49 |
| NPC04 | `NPC04_linh_canh_tre` | Lính canh cổng (trẻ) | ~20 | 178 | 123 | 15 | 49 |
| NPC05 | `NPC05_nghi_le` | Người phụ trách nghi lễ | ~70 | 146 | 71 | 12 | 39 |
| NPC06 | `NPC06_chu_thuong` | Chủ thương | ~40 | 172 | 94 | 12 | 37 |
| NPC07 | `NPC07_phu_thuong_1` | Phu thương đội 1 | ~25 | 175 | 91 | 11 | 35 |
| NPC08 | `NPC08_phu_thuong_2` | Phu thương đội 2 | ~35 | 165 | 87 | 11 | 35 |
| NPC09 | `NPC09_tho_thu_cong` | Thợ thủ công (nữ) | ~42 | 158 | 83 | 13 | 42 |
| NPC10 | `NPC10_tho_moc` | Thợ mộc | ~24 | 182 | 95 | 13 | 42 |
| NPC11 | `NPC11_giu_vuon` | Người giữ vườn | ~20 | 172 | 93 | 12 | 39 |
| NPC12 | `NPC12_nguoi_hau` | Người hầu tòa thành | ~30 | 160 | 86 | 13 | 42 |
| NPC13 | `NPC13_dan_nam_tre` | Dân làng nam trẻ | ~22 | 172 | 89 | 12 | 38 |
| NPC14 | `NPC14_dan_nam_tre_2` | Dân làng nam trẻ – màu 2 | ~22 | 172 | 89 | 12 | 38 |
| NPC15 | `NPC15_dan_thanh_nam_tre` | Dân làng nam trẻ (Mộc Thành) | ~22 | 172 | 89 | 12 | 38 |
| NPC16 | `NPC16_dan_nu_tre` | Dân làng nữ trẻ | ~20 | 160 | 83 | 12 | 38 |
| NPC17 | `NPC17_dan_nu_tre_2` | Dân làng nữ trẻ – màu 2 | ~20 | 160 | 83 | 12 | 38 |
| NPC18 | `NPC18_dan_thanh_nu_tre` | Dân làng nữ trẻ (Mộc Thành) | ~20 | 160 | 83 | 12 | 38 |
| NPC19 | `NPC19_dan_ong_gia` | Dân làng ông lão | ~68 | 162 | 77 | 12 | 37 |
| NPC20 | `NPC20_dan_ong_gia_2` | Dân làng ông lão – màu 2 | ~68 | 162 | 77 | 12 | 37 |
| NPC21 | `NPC21_dan_thanh_ong_gia` | Dân làng ông lão (Mộc Thành) | ~68 | 162 | 77 | 12 | 37 |
| NPC22 | `NPC22_dan_ba_gia` | Dân làng bà lão | ~70 | 148 | 73 | 12 | 37 |
| NPC23 | `NPC23_dan_ba_gia_2` | Dân làng bà lão – màu 2 | ~70 | 148 | 73 | 12 | 37 |
| NPC24 | `NPC24_dan_thanh_ba_gia` | Dân làng bà lão (Mộc Thành) | ~70 | 148 | 73 | 12 | 37 |
| NPC26 | `NPC26_nuoi_ngua_tan_thu` | Người nuôi ngựa Tân Thủ | — | 168 | — | 5 | 18 |
| NPC27 | `NPC27_nuoi_ngua_giao_thuong` | Người nuôi ngựa Giao Thương | — | 176 | — | 5 | 18 |
| NPC28 | `NPC28_phu_thuy_rung` | Phù thủy rừng | — | 150 | — | 5 | 18 |

Chiều cao thật so với nhân vật chính (170 cm). Biến thể dân làng: `_2` là bộ màu/kiểu tóc thứ hai, `dan_thanh_` là dân Mộc Thành (hoa văn rễ cây trên gấu áo, áo gilê / khăn choàng).

## 3. Hoạt ảnh của từng NPC

Tên anim trong library: `<action>_<huong>`, ví dụ `walk_down_right`, `flee_left`, `fish_up`. 8 hướng: `down, down_right, right, up_right, up, up_left, left, down_left`, mỗi hướng vẽ riêng, không lật gương.

Ký hiệu: **L** = lặp, **1** = chạy một lần rồi phát `animation_finished`. Nhóm: *cơ bản* / *sinh hoạt* / ⚠ *khi quái xuất hiện*.


**NPC01 – Trưởng làng Giao Thương**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@8, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `write_ledger` ghi sổ (6f@6, L), `count_coins` đếm tiền (6f@6, L), `point` chỉ đường (6f@7, 1), `listen` nghe, gật đầu (6f@5, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@11, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC02 – Chủ thành**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@7, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `brood` trầm tư, xoa thái dương (8f@5, L), `read_letter` đọc thư (6f@5, L), `point` chỉ đường (6f@7, 1), `listen` nghe, gật đầu (6f@5, L), `drink` uống nước (6f@6, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `command` ra lệnh (6f@8, 1), `retreat` lùi lại (8f@7, L), `scared` hoảng sợ, run (4f@10, L)

**NPC03 – Lính canh cổng (già)**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@8.5, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `halt` chặn lại (hạ giáo) (6f@8, 1), `look_around` nhìn quanh (che nắng) (8f@6, L), `stretch` vươn vai (8f@6, 1), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `salute` chào (6f@7, 1)  
- ⚠ Khi gặp quái: `alert` thủ thế (6f@10, 1), `charge` xông lên (8f@11, L), `thrust` đâm giáo (6f@14, 1), `block` đỡ khiên (6f@12, 1), `hurt` trúng đòn (4f@12, 1), `flee` bỏ chạy (8f@11, L)

**NPC04 – Lính canh cổng (trẻ)**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `halt` chặn lại (hạ giáo) (6f@8, 1), `look_around` nhìn quanh (che nắng) (8f@6, L), `stretch` vươn vai (8f@6, 1), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `salute` chào (6f@7, 1)  
- ⚠ Khi gặp quái: `alert` thủ thế (6f@10, 1), `charge` xông lên (8f@13, L), `thrust` đâm giáo (6f@14, 1), `block` đỡ khiên (6f@12, 1), `hurt` trúng đòn (4f@12, 1), `flee` bỏ chạy (8f@13, L)

**NPC05 – Người phụ trách nghi lễ**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `ritual` làm lễ, rung chuông (8f@6, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `listen` nghe, gật đầu (6f@5, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `ward` giơ gậy trừ tà (6f@8, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC06 – Chủ thương**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@9, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `call_help` vẫy gọi cứu (6f@8, L), `sell` mời mua hàng (6f@6, L), `count_coins` đếm tiền (6f@6, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `laugh` trò chuyện, cười (6f@8, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC07 – Phu thương đội 1**  
- Cơ bản: `idle` đứng yên (6f@6, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `cower` ngồi thụp ôm đầu (4f@8, L), `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L)

**NPC08 – Phu thương đội 2**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@8.5, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `cower` ngồi thụp ôm đầu (4f@8, L), `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@11, L)

**NPC09 – Thợ thủ công**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@9.5, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `stir_wax` khuấy nồi sáp (8f@8, L), `make_smoke_pouch` buộc túi khói (6f@7, L), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `pick_up` cúi nhặt đồ (8f@8, 1), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC10 – Thợ mộc**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@9, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `hammer` đóng búa (6f@10, L), `saw` cưa gỗ (6f@9, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `pick_up` cúi nhặt đồ (8f@8, 1), `stretch` vươn vai (8f@6, 1), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC11 – Người giữ vườn**  
- Cơ bản: `idle` đứng yên (6f@6, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `dig` xới đất bằng xẻng (8f@8, L), `water_plants` tưới cây (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC12 – Người hầu tòa thành**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `sweep` quét nhà (8f@8, L), `bow` cúi chào (6f@8, 1), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `listen` nghe, gật đầu (6f@5, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC13 – Dân làng nam trẻ**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC14 – Dân làng nam trẻ – màu 2**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC15 – Dân làng nam trẻ (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC16 – Dân làng nữ trẻ**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC17 – Dân làng nữ trẻ – màu 2**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC18 – Dân làng nữ trẻ (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC19 – Dân làng ông lão**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC20 – Dân làng ông lão – màu 2**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC21 – Dân làng ông lão (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC22 – Dân làng bà lão**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC23 – Dân làng bà lão – màu 2**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC24 – Dân làng bà lão (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (không kèm ghế) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC26 – Người nuôi ngựa Tân Thủ**  
- `idle` (6f@4, L), `walk` (8f@8, L), `talk` (6f@7, L), `feeding` cho ngựa ăn (8f@7, L), `cleaning` quét chuồng (8f@8, L)

**NPC27 – Người nuôi ngựa Giao Thương**  
- `idle` (6f@5, L), `walk` (8f@9, L), `talk` (6f@8, L), `feeding` cho ngựa ăn (8f@7, L), `inspecting` soi dây cương (8f@6, L)

**NPC28 – Phù thủy rừng**  
- `idle` (6f@3, L), `walk` (8f@6, L), `talk` (6f@6, L), `reading` đọc sách (8f@5, L), `casting` phóng phép (8f@8, 1; khung phóng: 5)

NPC26–NPC28 chưa có anim khi gặp quái (`scared`, `flee`, `cower`), nên giữ `can_flee = false`.

Biên độ tay được cường điệu theo tính cách (lính trẻ, chủ thương, thanh niên vung tay rộng; người già, người hầu, chủ thành chừng mực). Váy / áo dài là vải mềm bám theo chân: ngồi thì phủ lên đùi rồi rủ từ gối, chạy thì vạt váy vắt lên chân trước. Tạp dề thợ mộc rủ theo trọng lực và vắt qua đầu gối.

## 4. Cài NPC vào map

### 4.1. Scene

```
NPC01_TruongLang (CharacterBody3D)
├── CollisionShape3D
├── Sprite3D               ← BẮT BUỘC đúng tên "Sprite3D"
└── AnimationPlayer        ← Root Node = ".."
```

Thiết lập `Sprite3D` (giống `new_witch`):

| Thuộc tính | Giá trị |
|---|---|
| `pixel_size` | **0.0182** (track trong anim cũng tự đặt giá trị này) |
| `offset` | **(0, 56)** cho mọi NPC (khung 160, chân y = 136) |
| `billboard` | Enabled |
| `texture_filter` | Nearest |
| `shaded` | off |
| `alpha_cut` | Discard |

### 4.2. Nạp AnimationLibrary

1. Chọn AnimationPlayer → **Animation → Manage Animations… → Load Library**.
2. Chọn `res://assets/characters/npc_v1/NPCxx_<ten>/animations/<ten>_animations.tres`, để tên library rỗng.
3. Gọi:
   ```gdscript
   $AnimationPlayer.play("walk_down_right")
   ```
Tên anim giống hệt bản cũ (`<action>_<huong>`), nên script `scenes/npc/npc.gd` và các state hiện có dùng được luôn.

### 4.3. Chọn hướng theo camera

```gdscript
const DIRS := ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]

static func dir_from_vector(v: Vector3, cam: Camera3D) -> String:
	var right := cam.global_transform.basis.x
	right.y = 0
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0
	var sx := v.dot(right.normalized())
	var sy := v.dot(fwd.normalized())
	if absf(sx) + absf(sy) < 0.001:
		return ""
	var idx := wrapi(int(round(atan2(sx, -sy) / (PI / 4.0))), 0, 8)
	return DIRS[idx]
```

### 4.4. Script hiển thị dùng chung (gợi ý)

```gdscript
extends Node3D
## Hiển thị NPC: chọn anim theo hướng. Dán thêm DIRS + dir_from_vector() ở mục 4.3.

@export var anim_player: AnimationPlayer
var facing := "down"
var action := "idle"

func face_toward(world_dir: Vector3) -> void:
	var d := dir_from_vector(world_dir, get_viewport().get_camera_3d())
	if d != "":
		facing = d

func has_action(a: String) -> bool:
	return anim_player.has_animation("%s_%s" % [a, facing])

func play(new_action: String, restart := false) -> void:
	action = new_action
	var key := "%s_%s" % [action, facing]
	if restart or anim_player.current_animation != key:
		var pos := anim_player.current_animation_position
		anim_player.play(key)
		# đổi hướng giữa chừng anim lặp (walk/flee/carry_box) thì giữ nhịp chân
		if not restart and anim_player.get_animation(key).loop_mode != Animation.LOOP_NONE:
			anim_player.seek(fmod(pos, anim_player.current_animation_length), true)

func play_once(new_action: String) -> void:
	play(new_action, true)
	await anim_player.animation_finished
```

## 5. Gợi ý dùng anim trong AI

### 5.1. Sinh hoạt hằng ngày

- **Đứng một chỗ làm việc:** phát anim nghề (`hammer`, `stir_wax`, `fish`, `sweep`…) lặp. Các anim này chỉ có đồ cầm tay; bàn kê, gốc chặt, nồi sáp, bụi cây, mặt nước là vật thể của map (nồi sáp có sẵn trong `props/`), thỉnh thoảng chen `stretch`, `drink`, `look_around` (chạy 1 lần) rồi quay lại.
- **Trò chuyện với nhau:** đặt 2 NPC quay mặt vào nhau (dùng `face_toward`), luân phiên `talk` / `listen` / `laugh` mỗi 2–4 giây.
- **Buôn bán:** người bán `sell` (lặp) khi người chơi hoặc NPC khác đến gần, sau đó `count_coins`.
- **Giao hàng:** đi bằng `carry_box` (hoặc `carry_bucket`) tới điểm đích, đến nơi phát `hand_over` (1 lần, đưa gói hàng ra trước), rồi `walk` về.
- **Ngồi nghỉ:** `sit` **không kèm ghế**. Đặt NPC ngay trên ghế/băng ghế/gốc cây có sẵn trong map (mặt ngồi cao khoảng 0,45 m so với chân).
- **Khi người chơi bắt chuyện:** quay về phía người chơi rồi phát `talk`, kết thúc hội thoại bằng `wave` hoặc `bow` (người hầu), `salute` (lính).

### 5.2. Khi quái xuất hiện (⚠)

| Nhóm | Chuỗi gợi ý |
|---|---|
| Dân thường, thợ, phu, người hầu | `scared` 0.5–1 s → `flee` chạy **ngược hướng quái** → tới chỗ nấp thì `cower` (lặp) đến khi hết quái → `idle` |
| Người già (trưởng làng, ông/bà lão, nghi lễ) | như trên nhưng `flee` chậm (dáng chạy riêng của người già). Có thể bỏ qua `flee`, `cower` tại chỗ |
| Người phụ trách nghi lễ | `ward` (giơ gậy trừ tà, lặp) khi quái ở xa; quái tới gần thì `flee` → `cower` |
| Chủ thành | `command` (1 lần, chỉ tay ra lệnh cho lính) → `retreat` (lùi lại, lặp) → `scared` |
| Lính canh | `alert` (thủ thế) → `charge` (xông lên, lặp) → `thrust` (đâm) / `block` (đỡ khi bị đánh) / `hurt` (trúng đòn). Máu thấp thì `flee`. |

Hướng chạy: dùng `face_toward(npc.global_position - monster.global_position)` để NPC quay lưng lại quái rồi phát `flee`.

### 5.3. Tốc độ di chuyển

Dáng đi theo tuổi giống bản cũ. Vì `pixel_size` 0.0182 là tỉ lệ thật (1 m ngoài game = 1 m trong hình), tốc độ gợi ý theo m/s: người già 0,4–0,6; người lớn đi bộ 1,0–1,2, chạy 2,5–3,5; lính chạy `charge` 3,0–4,0. Chỉnh `AnimationPlayer.speed_scale` nếu chân bị trượt.

## 6. Chân dung hội thoại

Giống `new_witch`: khung **256×256**, trực diện, từ ngực lên, nền trơn xanh ngọc (122,168,150), viền ngoài 1 px; 11 biểu cảm theo thứ tự trong `portrait_order.json`:
`neutral, talk_0, talk_1, talk_2, happy, sad, funny, angry, indifferent, surprised, disappointed`.

- Khi NPC đang nói: lặp `talk_0 → talk_1 → talk_2` khoảng 6–8 hình/giây, nói xong trả về biểu cảm của câu thoại.
- Dùng từng file `<ten>_<bieu_cam>.png`, hoặc sheet `<ten>_portraits_sheet.png` (ô thứ `i` = biểu cảm thứ `i`, mỗi ô 256 px).
- Chủ thương đeo khăn che miệng nên các khung `talk_*` chỉ động phần mắt và mày.
- Muốn dùng trong Dialogic: tạo `.dch` mới (hoặc sửa `.dch` cũ) trỏ ảnh sang `res://assets/characters/npc_v1/...`; khung thoại 448×76 nên đặt `scale` khoảng 0.5 nếu muốn cùng cỡ với chân dung 128 cũ.

## 7. Đạo cụ đi kèm (`props/`)

| File | Khung | Bố cục | Dùng cho |
|---|---|---|---|
| `xe_hang_do_sheet.png` | 240×160, chân y = 136 | 8 cột = 8 hướng, ảnh tĩnh | Xe kéo hàng đổ nghiêng của **Chủ thương** (NPC06) |
| `noi_sap_sheet.png` | 160×160, chân y = 136 | 6 cột (lửa + hơi sáp, lặp 8 fps) × 8 hàng hướng | Kiềng, nồi sáp, bếp lửa và giàn thảo dược của **Thợ thủ công** (NPC09). Đặt nồi ngay trước NPC (cách khoảng 0,45 m) rồi cho NPC phát `stir_wax` |

Sprite3D cho đạo cụ: `pixel_size` **0.0182**, `offset` **(0, 56)**. Thông tin khung trong `props/props.json`.

## 8. Lưu ý

- Godot tự tạo file `.import` khi mở project (không kèm sẵn file `.import` / `.uid`). Thư mục này chưa được scene nào tham chiếu; bản cũ `assets/characters/npc` giữ nguyên.
- Đồ cầm tay (giáo, khiên, búa, cưa, rìu, xẻng, bình tưới, cần câu, chổi, que khuấy, xô, thùng, cốc, thư, xu, sổ) đã vẽ trong anim. Đồ mang theo người (giáo, gậy chuông, gậy chống, sổ, giỏ) tự ẩn khi nhân vật cần cả hai tay.
- **Không có vật thể môi trường trong anim**: ghế (`sit`), gốc chặt (`chop_wood`), bàn kê (`hammer`, `saw`), nồi (`stir_wax`), bụi cây (`water_plants`), mặt nước (`fish`) phải đặt riêng trong map.
- Các NPC không dùng màu xanh lá tươi (dành cho VFX hệ Mộc).
