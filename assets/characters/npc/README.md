# NPC làng Mộc Thành (`assets/characters/npc`)

Toàn bộ NPC của khu **Mộc Thành** (theo tài liệu *art-spec-npc-lang-moc-thanh*). Mỗi NPC một thư mục, đặt tên theo **mã + tên**: `NPCxx_<ten>`. Bên trong làm giống hệt `assets/characters/witch` và `owl`: một spritesheet chung, một `AnimationLibrary`, và chân dung hội thoại.

## 1. Cấu trúc

```
assets/characters/npc/
├── README.md
├── portrait_order.json            thứ tự biểu cảm trong sheet chân dung
├── props/                         đạo cụ môi trường đi kèm (xe hàng đổ, nồi sáp)
└── NPCxx_<ten>/
    ├── spritesheets/   <ten>_spritesheet.png   (MỘT sheet chung chứa toàn bộ anim, 8 hướng)
    │                   <ten>_spritesheet.json  (mã, tên, tuổi, chiều cao, bố cục anim: first_row, frames, fps, loop)
    ├── animations/     <ten>_animations.tres   (AnimationLibrary cho AnimationPlayer)
    └── dialog_portraits/
                        <ten>_<bieu_cam>.png    (11 biểu cảm, 128×128, giống phù thủy)
                        <ten>_portraits_sheet.png (11 biểu cảm ghép ngang, 1408×128)
```

## 2. Danh sách NPC

Tất cả dùng khung **128×128**, chân chạm **y = 106**, **8 cột** (`hframes = 8`), `vframes = số anim × 8`. Cùng tỉ lệ pixel với phù thủy: phù thủy (thiếu niên) cao khoảng 48 px không tính mũ, người lớn cao hơn, người già thấp và khom.

| Mã | Thư mục | NPC | Tuổi | Cao (px) | Kiểu dáng đi | Số anim | vframes |
|---|---|---|---|---|---|---|---|
| NPC01 | `NPC01_truong_lang` | Trưởng làng Giao Thương | ~60 | 50 | ông già béo, khom | 12 | 96 |
| NPC02 | `NPC02_chu_thanh` | Chủ thành | ~45 | 64 | quý tộc | 12 | 96 |
| NPC03 | `NPC03_linh_canh_gia` | Lính canh cổng (già) | ~55 | 57 | lính già | 15 | 120 |
| NPC04 | `NPC04_linh_canh_tre` | Lính canh cổng (trẻ) | ~20 | 61 | lính trẻ | 15 | 120 |
| NPC05 | `NPC05_nghi_le` | Người phụ trách nghi lễ | ~70 | 45 | bà lão khom | 12 | 96 |
| NPC06 | `NPC06_chu_thuong` | Chủ thương | ~40 | 57 | nam trung niên | 12 | 96 |
| NPC07 | `NPC07_phu_thuong_1` | Phu thương đội 1 | ~25 | 59 | thanh niên gầy | 11 | 88 |
| NPC08 | `NPC08_phu_thuong_2` | Phu thương đội 2 | ~35 | 54 | nam trung niên đậm | 11 | 88 |
| NPC09 | `NPC09_tho_thu_cong` | Thợ thủ công | ~42 | 54 | nữ trung niên | 13 | 104 |
| NPC10 | `NPC10_tho_moc` | Thợ mộc | ~24 | 60 | thanh niên vạm vỡ | 13 | 104 |
| NPC11 | `NPC11_giu_vuon` | Người giữ vườn | ~20 | 58 | thanh niên gầy | 12 | 96 |
| NPC12 | `NPC12_nguoi_hau` | Người hầu tòa thành | ~30 | 53 | người hầu nữ | 13 | 104 |
| NPC13 | `NPC13_dan_nam_tre` | Dân làng nam trẻ | ~22 | 57 | thanh niên | 12 | 96 |
| NPC14 | `NPC14_dan_nam_tre_2` | Dân làng nam trẻ – màu 2 | ~22 | 57 | thanh niên | 12 | 96 |
| NPC15 | `NPC15_dan_thanh_nam_tre` | Dân làng nam trẻ (Mộc Thành) | ~22 | 57 | thanh niên | 12 | 96 |
| NPC16 | `NPC16_dan_nu_tre` | Dân làng nữ trẻ | ~20 | 53 | nữ trẻ | 12 | 96 |
| NPC17 | `NPC17_dan_nu_tre_2` | Dân làng nữ trẻ – màu 2 | ~20 | 53 | nữ trẻ | 12 | 96 |
| NPC18 | `NPC18_dan_thanh_nu_tre` | Dân làng nữ trẻ (Mộc Thành) | ~20 | 53 | nữ trẻ | 12 | 96 |
| NPC19 | `NPC19_dan_ong_gia` | Dân làng ông lão | ~68 | 50 | ông lão chống gậy | 12 | 96 |
| NPC20 | `NPC20_dan_ong_gia_2` | Dân làng ông lão – màu 2 | ~68 | 50 | ông lão chống gậy | 12 | 96 |
| NPC21 | `NPC21_dan_thanh_ong_gia` | Dân làng ông lão (Mộc Thành) | ~68 | 50 | ông lão chống gậy | 12 | 96 |
| NPC22 | `NPC22_dan_ba_gia` | Dân làng bà lão | ~70 | 46 | bà lão khom | 12 | 96 |
| NPC23 | `NPC23_dan_ba_gia_2` | Dân làng bà lão – màu 2 | ~70 | 46 | bà lão khom | 12 | 96 |
| NPC24 | `NPC24_dan_thanh_ba_gia` | Dân làng bà lão (Mộc Thành) | ~70 | 46 | bà lão khom | 12 | 96 |

Biến thể dân làng: `_2` là bộ màu thứ hai, `dan_thanh_` là dân Mộc Thành (có hoa văn rễ cây). Có thể đặt nhiều bản cùng lúc để làng đông người mà không trùng.

## 3. Hoạt ảnh của từng NPC

Tên anim trong library: `<action>_<huong>`, ví dụ `walk_down_right`, `flee_left`, `fish_up`. 8 hướng: `down, down_right, right, up_right, up, up_left, left, down_left`, mỗi hướng vẽ riêng, không lật gương.

Ký hiệu: **L** = lặp, **1** = chạy một lần rồi phát `animation_finished`. Nhóm: *cơ bản* / *sinh hoạt* / ⚠ *khi quái xuất hiện*.


**NPC01 – Trưởng làng Giao Thương**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@8, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `write_ledger` ghi sổ (6f@6, L), `count_coins` đếm tiền (6f@6, L), `point` chỉ đường (6f@7, 1), `listen` nghe, gật đầu (6f@5, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@11, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC02 – Chủ thành**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@7, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `brood` trầm tư, xoa thái dương (8f@5, L), `read_letter` đọc thư (6f@5, L), `point` chỉ đường (6f@7, 1), `listen` nghe, gật đầu (6f@5, L), `drink` uống nước (6f@6, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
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
- Sinh hoạt: `ritual` làm lễ, rung chuông (8f@6, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `listen` nghe, gật đầu (6f@5, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `ward` giơ gậy trừ tà (6f@8, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC06 – Chủ thương**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@9, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `call_help` vẫy gọi cứu (6f@8, L), `sell` mời mua hàng (6f@6, L), `count_coins` đếm tiền (6f@6, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `laugh` trò chuyện, cười (6f@8, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC07 – Phu thương đội 1**  
- Cơ bản: `idle` đứng yên (6f@6, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `cower` ngồi thụp ôm đầu (4f@8, L), `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L)

**NPC08 – Phu thương đội 2**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@8.5, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `drink` uống nước (6f@6, L)  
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
- Sinh hoạt: `dig` ngồi xới đất (8f@8, L), `water_plants` tưới cây (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC12 – Người hầu tòa thành**  
- Cơ bản: `idle` đứng yên (6f@4, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@7, L)  
- Sinh hoạt: `sweep` quét nhà (8f@8, L), `bow` cúi chào (6f@8, 1), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `hand_over` trao hàng (6f@7, 1), `pick_up` cúi nhặt đồ (8f@8, 1), `listen` nghe, gật đầu (6f@5, L), `drink` uống nước (6f@6, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@12, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC13 – Dân làng nam trẻ**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC14 – Dân làng nam trẻ – màu 2**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC15 – Dân làng nam trẻ (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `chop_wood` bổ củi (6f@9, L), `carry_box` bê thùng hàng (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@14, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC16 – Dân làng nữ trẻ**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC17 – Dân làng nữ trẻ – màu 2**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC18 – Dân làng nữ trẻ (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@5, L), `walk` đi bộ (8f@10, L), `talk` nói chuyện (6f@8, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `carry_bucket` xách xô (vừa đi) (8f@9, L), `laugh` trò chuyện, cười (6f@8, L), `pick_up` cúi nhặt đồ (8f@8, 1), `sit` ngồi nghỉ (có gốc cây) (6f@4, L)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@13, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC19 – Dân làng ông lão**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC20 – Dân làng ông lão – màu 2**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC21 – Dân làng ông lão (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `fish` câu cá (8f@5, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `drink` uống nước (6f@6, L), `point` chỉ đường (6f@7, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC22 – Dân làng bà lão**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC23 – Dân làng bà lão – màu 2**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

**NPC24 – Dân làng bà lão (Mộc Thành)**  
- Cơ bản: `idle` đứng yên (6f@3, L), `walk` đi bộ (8f@6, L), `talk` nói chuyện (6f@6, L)  
- Sinh hoạt: `wave` vẫy tay (6f@8, 1), `sell` mời mua hàng (6f@6, L), `sit` ngồi nghỉ (có gốc cây) (6f@4, L), `laugh` trò chuyện, cười (6f@8, L), `pray` cầu nguyện (6f@4, L), `pick_up` cúi nhặt đồ (8f@8, 1)  
- ⚠ Khi gặp quái: `scared` hoảng sợ, run (4f@10, L), `flee` bỏ chạy (8f@9, L), `cower` ngồi thụp ôm đầu (4f@8, L)

## 4. Cài NPC vào map

### 4.1. Scene

```
NPC01_TruongLang (CharacterBody3D)
├── CollisionShape3D
├── Sprite3D               ← BẮT BUỘC đúng tên "Sprite3D"
└── AnimationPlayer        ← Root Node = ".."
```

Thiết lập `Sprite3D` (giống phù thủy):

| Thuộc tính | Giá trị |
|---|---|
| `pixel_size` | **0.03125** (cùng phù thủy và quái Mộc) |
| `offset` | **(0, 42)** cho mọi NPC (khung 128, chân y = 106) |
| `billboard` | Enabled |
| `texture_filter` | Nearest |
| `shaded` | off |
| `alpha_cut` | Discard |

### 4.2. Nạp AnimationLibrary

1. Chọn AnimationPlayer → **Animation → Manage Animations… → Load Library**.
2. Chọn `res://assets/characters/npc/NPCxx_<ten>/animations/<ten>_animations.tres`, để tên library rỗng.
3. Gọi:
   ```gdscript
   $AnimationPlayer.play("walk_down_right")
   ```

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

- **Đứng một chỗ làm việc:** phát anim nghề (`hammer`, `stir_wax`, `fish`, `sweep`…) lặp, thỉnh thoảng chen `stretch`, `drink`, `look_around` (chạy 1 lần) rồi quay lại.
- **Trò chuyện với nhau:** đặt 2 NPC quay mặt vào nhau (dùng `face_toward`), luân phiên `talk` / `listen` / `laugh` mỗi 2–4 giây.
- **Buôn bán:** người bán `sell` (lặp) khi người chơi hoặc NPC khác đến gần, sau đó `count_coins`.
- **Giao hàng:** đi bằng `carry_box` (hoặc `carry_bucket`) tới điểm đích, đến nơi phát `hand_over` (1 lần, thùng biến mất ở 2 khung cuối), rồi `walk` về.
- **Ngồi nghỉ:** `sit` đã có sẵn gốc cây dưới mông. Đặt NPC ngay chỗ muốn ngồi là được.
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

### 5.3. Dáng đi theo tuổi, vóc dáng

Mỗi NPC có dáng đi và dáng chạy riêng. Tốc độ phát anim đã khớp với độ dài bước. Tốc độ di chuyển ngoài game gợi ý như sau (m/s, với `pixel_size` 0.03125):

| Kiểu dáng | Đi bộ | Chạy (`flee`/`charge`) |
|---|---|---|
| ông già béo, khom | 0.2 | 0.3 |
| quý tộc | 0.5 | 1.2 |
| lính già | 0.5 | 0.9 |
| lính trẻ | 0.8 | 1.5 |
| bà lão khom | 0.1 | 0.1 |
| nam trung niên | 0.5 | 1.0 |
| thanh niên gầy | 0.8 | 1.8 |
| nam trung niên đậm | 0.4 | 0.7 |
| nữ trung niên | 0.4 | 0.8 |
| thanh niên vạm vỡ | 0.6 | 1.2 |
| người hầu nữ | 0.4 | 0.7 |
| thanh niên | 0.7 | 1.5 |
| nữ trẻ | 0.5 | 0.9 |
| ông lão chống gậy | 0.2 | 0.2 |

Muốn chân không bị trượt, có thể chỉnh `AnimationPlayer.speed_scale = tốc_độ_thực / tốc_độ_gợi_ý`.

## 6. Chân dung hội thoại

Giống phù thủy: khung 128×128, cắt từ vai trở lên, 11 biểu cảm theo thứ tự trong `portrait_order.json`:
`neutral, talk_0, talk_1, talk_2, happy, sad, funny, angry, indifferent, surprised, disappointed`.

- Khi NPC đang nói: lặp `talk_0 → talk_1 → talk_2` khoảng 6–8 hình/giây, nói xong trả về biểu cảm của câu thoại.
- Có thể dùng từng file `<ten>_<bieu_cam>.png`, hoặc sheet ghép `<ten>_portraits_sheet.png` (ô thứ `i` = biểu cảm thứ `i`, mỗi ô 128 px).
- Chủ thương đeo khăn che miệng nên các khung `talk_*` chỉ động phần mắt và mày.

## 7. Đạo cụ đi kèm (`props/`)

| File | Khung | Bố cục | Dùng cho |
|---|---|---|---|
| `xe_hang_do_sheet.png` | 192×128, chân y = 100 | 8 cột = 8 hướng, ảnh tĩnh | Xe kéo hàng đổ nghiêng của **Chủ thương** (NPC06), đặt trên đường tới Làng Giao Thương |
| `noi_sap_sheet.png` | 128×128, chân y = 106 | 6 cột (lửa + hơi sáp, lặp 8 fps) × 8 hàng hướng | Nồi nấu sáp + giàn thảo dược của **Thợ thủ công** (NPC09). Đặt cạnh NPC rồi cho NPC phát `stir_wax` |

Sprite3D cho đạo cụ: `pixel_size` 0.03125, `offset` = **(0, 36)** cho xe, **(0, 42)** cho nồi. Thông tin khung có trong `props/props.json`.

## 8. Lưu ý

- Godot tự tạo file `.import` khi mở project. Sheet lớn nhất là 1024×15360 (Lính canh, 15 anim), dưới giới hạn 16384 của Godot.
- Đạo cụ cầm tay (cần câu, rìu, thùng hàng, xô, ly, thư, xu…) đã vẽ sẵn trong từng hoạt ảnh. Đồ mang theo người (giáo, gậy chuông, gậy chống) tự ẩn khi nhân vật cần hai tay làm việc khác.
- Vì đầu chibi lớn, các động tác "giơ tay qua đầu" được làm thành giơ tay cạnh đầu (bổ củi, vươn vai).
- Các NPC không dùng màu xanh lá tươi (dành cho VFX hệ Mộc). Người giữ vườn là NPC có nhiều màu xanh nhất nhưng vẫn là xanh xám rêu.

Bản xem trước (đủ 8 hướng, mọi anim, chân dung): https://claude.ai/artifact/X8rzomwmwPSGU3bYcoEA7v

