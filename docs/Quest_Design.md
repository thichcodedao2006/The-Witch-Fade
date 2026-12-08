# QUEST DESIGN – THE WITCH FADE

*Tài liệu thiết kế nhiệm vụ khu vực khởi đầu và Mộc Thành — Đồng bộ theo **Mộc Thành v3** (Google Drive `Quest_Design`) và mã nhiệm vụ thống nhất không trùng lặp trong project.*

---

## 1. Tổng quan

Tài liệu mô tả toàn bộ tuyến nhiệm vụ tại khu vực khởi đầu và Mộc Thành:
- Giới thiệu thế giới và mối đe dọa từ bầy Ong rừng thông qua sự kiện giải cứu thương đội (`SQ-MOC-01`).
- Giúp người chơi làm quen chiến đấu qua nhiệm vụ giải cứu Làng Tân Thủ (`MQ-MOC-01`).
- Bổ sung hoạt động phụ như câu cá (`SQ-MOC-02`), thu thập vật phẩm (`SQ-MOC-03`), dọn dẹp quái (`SQ-MOC-04`) và phá hủy vật cản (`SQ-MOC-05`).
- Yêu cầu người chơi chứng minh năng lực tại Làng Giao Thương (`MQ-MOC-02`), điều tra nguyên nhân (`MQ-MOC-03A`), chuẩn bị (`MQ-MOC-03B`), tiến vào Dungeon tổ Ong đánh bại Ong chúa (`MQ-MOC-04`), rồi quay về nhận Thư giới thiệu (`MQ-MOC-05`).
- Tiếp nối sang tuyến cốt truyện chính tại Mộc Thành và Khu rừng 2 (`MQ-MOC-06` → `MQ-MOC-10`, giữ nguyên diễn biến Mộc Hươu và dịch số mã từ `06` trở đi để không trùng với các mã `03A/03B/04/05` của v3).

---

## 2. Chú thích vị trí trên bản đồ

| Ký hiệu | Địa điểm | Chức năng |
| :---: | :--- | :--- |
| **1** | Làng Tân Thủ | Khu vực khởi đầu, nơi người chơi làm quen thế giới và giải cứu dân làng. |
| **2** | Hồ | Khu vực câu cá và các hoạt động phụ liên quan (`SQ-MOC-02`). |
| **3** | Làng Giao Thương | Gặp Trưởng làng, chứng minh năng lực, điều tra và chuẩn bị đối đầu Ong chúa. |
| **4** | Khu rừng 1 | Khu vực khám phá, điều tra dấu vết và tiến tới tổ Ong. |
| **5** | Mộc Thành | Kinh đô hệ Mộc, gặp Chủ thành, nhận tuyến Mộc Hươu và Mảnh chìa khóa Mộc. |
| **6** | Khu rừng 2 | Khu vực điều tra dấu vết Mộc Hươu, thu thập nguyên liệu và dựng tế đàn. |
| **7** | Chỗ vào đánh Boss | Khu vực dẫn vào đấu trường Boss Mộc Hươu. |
| **8** | Chỗ đánh Boss cuối | Đấu trường diễn ra trận chiến Boss Mộc Hươu. |

**Các địa điểm phụ:**
- **A – Tuyến đường giải cứu thương đội:** Khu vực thương đội bị bầy Ong rừng bao vây.
- **E – Khu vực nhiệm vụ phụ:** Các điểm thu thập vật phẩm, tiêu diệt quái hoặc phá hủy vật cản.
- **F – Dungeon tổ Ong chúa:** Hệ thống hang động tổ Ong dưới lòng đất thuộc Khu rừng 1, nơi diễn ra trận chiến Ong chúa.

---

## 3. Quest Flow – Tổng quan tuyến nhiệm vụ (v3)

| Thứ tự | Vị trí | Mã Quest | Nội dung | Kết quả |
| :---: | :---: | :--- | :--- | :--- |
| 1 | A | `SQ-MOC-01` | Giải cứu thương đội khỏi bầy Ong | Biết tình hình Làng Tân Thủ và Làng Giao Thương; mở khóa `MQ-MOC-01`. |
| 2 | 1 | `MQ-MOC-01` | Giải cứu Làng Tân Thủ | Nhận danh tiếng và thông tin về khu rừng. |
| 3 | 2 | `SQ-MOC-02` | Câu cá cùng ngư dân *(tự do)* | Nhận Cần Câu Tre & phần thưởng câu cá (không khóa mạch chính). |
| 4 | 3 | `MQ-MOC-02` | Gặp Trưởng làng Giao Thương – Chứng minh năng lực | Được yêu cầu hoàn thành 2–3 nhiệm vụ phụ tại Khu E. |
| 5 | E | `SQ-MOC-03` / `04` / `05` | Thu thập vật phẩm / Dọn dẹp khu vực / Phá hủy vật cản | Được Trưởng làng công nhận năng lực. |
| 6 | 3 / 4 | `MQ-MOC-03A` | Điều tra nguyên nhân bầy Ong tấn công | Thu thập đủ manh mối về nơi làm tổ và nguồn thức ăn bị xáo trộn. |
| 7 | 3 / 4 | `MQ-MOC-03B` | Chuẩn bị đẩy lùi bầy Ong | Thu thập nguyên liệu, nhận vật phẩm hỗ trợ và mở điều kiện vào Dungeon F. |
| 8 | F | `MQ-MOC-04` | Tiêu diệt Ong chúa | Đánh bại Boss mở đầu Ong chúa trong Dungeon tổ Ong. |
| 9 | 3 | `MQ-MOC-05` | Báo cáo và nhận thư giới thiệu | Nhận Thư giới thiệu đến Mộc Thành. |
| 10 | 5 | `MQ-MOC-06` | Xin phép vào Khu rừng 2 *(cũ: MQ-MOC-03)* | Trình thư, gặp Chủ thành, mở quyền vào Khu rừng 2. |
| 11 | 5 / 6 | `MQ-MOC-07A..E` | Truy tìm dấu vết & chuẩn bị lễ vật / dựng tế đàn *(cũ: MQ-MOC-04A..E)* | Hoàn thành cả hai điều kiện triệu hiện Mộc Hươu. |
| 12 | 6 / 7 | `MQ-MOC-08` | Triệu hiện Mộc Hươu *(cũ: MQ-MOC-05)* | Mộc Hươu xuất hiện tại đấu trường Boss. |
| 13 | 8 | `MQ-MOC-09` | Đối đầu Mộc Hươu *(cũ: MQ-MOC-06)* | Đánh bại Boss cuối khu vực Mộc. |
| 14 | 5 | `MQ-MOC-10` | Nhận Mảnh chìa khóa Mộc *(cũ: MQ-MOC-07)* | Hoàn thành khu vực Mộc, mở tiến trình khu vực tiếp theo. |

> **Lưu ý:** Tuyến Ong chúa (`MQ-MOC-04`) là Boss của phần mở đầu, không thay thế trận chiến Boss cuối Mộc Hươu (`MQ-MOC-09`) tại vị trí 8.

---

## 4. Chi tiết tuyến khởi đầu & Ong chúa (Mộc Thành v3)

### 4.1. `SQ-MOC-01` – Giải cứu thương đội
- **Vị trí:** A – Tuyến đường giải cứu thương đội.
- **NPC nhận / trả:** Tự kích hoạt khi tiến vào khu vực A (`moc.ambush.seen`) / Chủ thương.
- **Điều kiện mở khóa:** Tiến đến khu vực A.
- **Mục tiêu:** Phát hiện thương đội bị Ong rừng bao vây → đánh bại toàn bộ Ong phục kích (5 con) → nói chuyện với Chủ thương.
- **Phần thưởng / mở khóa:** 30 Vàng, cờ `moc.merchant.saved`, mở khóa `MQ-MOC-01`.

### 4.2. `MQ-MOC-01` – Giải cứu Làng Tân Thủ
- **Vị trí:** 1 – Làng Tân Thủ.
- **NPC nhận / trả:** Kích hoạt khi tiến gần Làng Tân Thủ / NPC đại diện trong làng.
- **Điều kiện mở khóa:** Hoàn thành `SQ-MOC-01 – Giải cứu thương đội` (`quest.sq_moc_01.done`).
- **Mục tiêu:** Dọn bầy Ong vây cổng làng (6 con) → giải cứu dân làng khỏi bầy Ong trong làng (10 con) → báo cáo tình hình với dân làng / đại diện làng.
- **Phần thưởng / mở khóa:** 50 Vàng, 150 XP, cờ `moc.village.unlocked`, mở đường sang Làng Giao Thương.

### 4.3. `SQ-MOC-02` – Câu cá cùng ngư dân
- **Vị trí:** 2 – Hồ (và các điểm câu ven hồ/suối trên bản đồ).
- **NPC nhận / trả:** Lão Ngư Dân tại khu vực hồ.
- **Điều kiện mở khóa:** Tiếp cận khu vực hồ (mở tự do, không khóa tuyến chính).
- **Mục tiêu:** Nói chuyện với Lão Ngư Dân nhận **Cần Câu Tre** (`can_cau`) → tham gia minigame câu cá tại các hồ → câu đủ yêu cầu (**2 Cá Rô Suối**, **1 Cá Lóc Bạc**, **1 Cá Mộc Linh**) → nộp cá cho Lão Ngư Dân.
- **Phần thưởng / mở khóa:** 100 Vàng, 150 XP, cờ `moc.fishing.completed`, giữ lại Cần Câu Tre để tiếp tục câu tự do.

### 4.4. `MQ-MOC-02` – Chứng minh năng lực tại Làng Giao Thương *(v3 – dự kiến triển khai)*
- **Vị trí:** 3 – Làng Giao Thương & E – Khu vực nhiệm vụ phụ.
- **NPC nhận / trả:** Trưởng làng Giao Thương.
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-01 – Giải cứu Làng Tân Thủ`.
- **Mục tiêu:** Gặp Trưởng làng → hoàn thành 2–3 nhiệm vụ phụ trong nhóm `SQ-MOC-03`, `SQ-MOC-04`, `SQ-MOC-05` tại Khu E → quay lại báo cáo Trưởng làng.
- **Phần thưởng / mở khóa:** Cờ `village_trust_earned`, mở khóa `MQ-MOC-03A`.

### 4.5. Bộ nhiệm vụ phụ Khu E (`SQ-MOC-03`, `SQ-MOC-04`, `SQ-MOC-05`) *(v3 – dự kiến triển khai)*
- **`SQ-MOC-03` – Thu thập vật phẩm:** Nói chuyện NPC tại Khu E → thu thập đủ vật phẩm quanh khu vực → giao lại nhận vàng/tiêu hao.
- **`SQ-MOC-04` – Dọn dẹp khu vực:** Nhận yêu cầu từ NPC tại Khu E → tiêu diệt nhóm quái chỉ định → báo cáo lại.
- **`SQ-MOC-05` – Phá hủy vật cản:** Nhận yêu cầu dọn vật cản → phá hủy các vật thể được đánh dấu (thùng hàng / thân cây đổ / tổ ong nhỏ) → báo cáo lại.

### 4.6. `MQ-MOC-03A` – Điều tra nguyên nhân bầy Ong tấn công *(Cập nhật địa hình 3 tầng)*
- **Vị trí:** 3 – Làng Giao Thương và 4 – Khu rừng 1 (Rừng Mật Tây, gồm 3 tầng: Tầng 1 độ cao 3m, Tầng 2 độ cao 5m, Tầng 3 độ cao 7m).
- **NPC nhận / trả:** Trưởng làng Giao Thương.
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-02 – Chứng minh năng lực`.
- **Mục tiêu (`sequential = true`):**
  1. **Hỏi tin tại Làng (`moc.clue.village_info = 2`):** Hỏi thăm **Thương nhân** (`Merchant`) và **Tráng Đinh Làng** (`VillageScout`).
  2. **Tầng 1 – Xe đẩy hàng & Phục kích (`moc.khu1.t1_ambush_cleared`):** Tiến vào tầng 1 kiểm tra `WreckedCart_Khu1` (hoặc đi qua vùng chân cầu thang lên tầng 2 `T1_CartBypassZone`) → chạy **Cutscene Xe đẩy hàng** kèm bầy 5 Ong rừng từ rìa tầng 2 lao xuống → đánh bại nhóm phục kích, Entity chỉ hướng lên tầng 2.
  3. **Tầng 2 – Tổ giả (`moc.khu1.t2_decoy_checked`):** Lên tầng 2 kiểm tra cụm tổ ong nghi vấn `DecoyHive_T2` → phát hiện chỉ là tổ tiền tiêu bỏ hoang.
  4. **Tầng 2 – Giải cứu Tiều phu (`moc.khu1.t2_rescued`):** Đánh đuổi 4 Ong rừng vây `T2_ForestWoodcutter` → anh Tiều phu chỉ đường cầu thang lên tầng 3 (bị thân cây đổ chặn, dùng phép Hỏa đốt) và cảnh báo về lũ **Ong Tinh Anh** trên đỉnh.
  5. **Tầng 3 – 2 Dấu vết quanh tán cây vàng (`moc.clues.t3 = 2`):** Kiểm tra vệt sáp `WaxTrail_Approach` và rễ cây bị cày xới `DisturbedHive_Khu1`.
  6. **Tầng 3 – Đánh đội Ong Tinh Anh & Cutscene rút vào hang (`moc.hive.found`):** Đối đầu **2 Ong Tinh Anh + 3 Ong thường** (`T3_EliteGuards`). Khi hạ 1 Ong Tinh Anh và đánh con Tinh Anh cuối cùng xuống `≤ 25% HP` (tự giữ sống ở 1 HP), chạy **Cutscene Ong Tinh Anh rút vào hang**: con Ong Tinh Anh cuối hoảng loạn bay chui vào `BeehiveMound` ngụy trang dưới tán cây vàng, camera xoay bám theo rồi hạ thấp nhìn chính diện mặt trước cửa hang (tránh bị cây che). Witch & Entity phát hiện luồng khí nọc đậm đặc không thể vào tay không → quay về báo Trưởng làng. *(Nếu cố tiến sát cửa hang trước khi mở `moc.hive.unlocked`, người chơi sẽ bị luồng khí nọc đẩy lùi kèm thoại nhắc.)*
- **Phần thưởng / mở khóa:** 60 Vàng, 120 XP, cờ `bee_clues_complete`, mở khóa `MQ-MOC-03B`.

### 4.7. `MQ-MOC-03B` – Chuẩn bị đối phó bầy Ong
- **Vị trí:** 3 – Làng Giao Thương và 4 – Khu rừng 1.
- **NPC nhận / trả:** Trưởng làng Giao Thương (chế tạo tại **Thợ Thủ Công** `Craftsman`).
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-03A`.
- **Mục tiêu:** Thu thập **3 Thảo Dược Đậm Mùi** (`thao_duoc_dam_mui`, đặt trên Tầng 2) và **4 Sáp Ong Cứng** (`sap_ong_cung`, từ các tổ ong nhỏ, ong tuần tra hoặc phần thưởng từ Ong Tinh Anh) — cho phép gom sẵn trong lúc leo 3 tầng ở `03A` → mang tới Thợ Thủ Công chế thành **Thuốc Mỡ Sáp Thảo Dược** (`thuoc_mo_khang_ong`) → quay về báo cáo Trưởng làng.
- **Cơ chế hỗ trợ chiến đấu:** Khi dùng **Thuốc Mỡ Sáp Thảo Dược** (bấm phím `[F]` trên HUD hoặc dùng ngay tại hộp thoại xác nhận trước cửa `BeehiveMound`), người chơi nhận buff `moc.buff.queen_resist` giúp **giảm 20% sát thương từ Ong Chúa** trong suốt trận đấu (tự tắt khi Ong Chúa bị tiêu diệt).
- **Phần thưởng / mở khóa:** 80 Vàng, 150 XP, cờ `bee_preparation_complete` và `moc.hive.unlocked` (mở khóa trực tiếp lối vào Dungeon tổ Ong cho `MQ-MOC-04`).

### 4.8. `MQ-MOC-04` – Tiêu diệt Ong chúa
- **Vị trí:** F – Dungeon tổ Ong chúa (đỉnh Tầng 3 Khu rừng 1).
- **NPC nhận / trả:** Trưởng làng Giao Thương.
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-03A` và `MQ-MOC-03B` (Trưởng làng trực tiếp mở khóa cửa Hang Ong sau khi báo cáo `03B`).
- **Mục tiêu:** Quay lại cửa Hang Ong `BeehiveMound` trên đỉnh Tầng 3 và bước vào hang (`moc.hive.entered`, có hộp thoại nhắc bôi **Thuốc Mỡ Sáp Thảo Dược**; camera hạ thấp sau lưng hướng mặt trước cửa hang và sáng trắng màn hình) → vượt 4 khoang tổ có **6 Ong Tinh Anh + Ong thường** → đánh bại **Ong Chúa** tại phòng cuối.
- **Phần thưởng / mở khóa:** 50 Vàng, 150 XP, tự động mở `MQ-MOC-05`.

### 4.9. `MQ-MOC-05` – Báo cáo và nhận thư giới thiệu
- **Vị trí:** 3 – Làng Giao Thương.
- **NPC nhận / trả:** Tự kích hoạt ngay sau khi xong `MQ-MOC-04` (`auto_start = true`) / Trưởng làng Giao Thương.
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-04 – Tiêu diệt Ong chúa` (`quest.mq_moc_04.done`).
- **Mục tiêu:** Quay về Làng Giao Thương báo cáo kết quả tiêu diệt Ong Chúa cho Trưởng làng.
- **Phần thưởng / mở khóa:** 80 Vàng, 100 XP, vật phẩm **Thư giới thiệu** (`thu_gioi_thieu`), cờ `moc.letter.received`, mở khóa `MQ-MOC-06`.

---

## 5. Chi tiết tuyến Mộc Thành & Mộc Hươu (Vị trí 5–8, đánh số đồng bộ sau v3)

> Giữ nguyên toàn bộ diễn biến cốt truyện Mộc Thành & Mộc Hươu từ bản thiết kế trước, chỉ dịch số mã từ `MQ-MOC-06` trở đi để không trùng với mã `03A/03B/04/05` của v3.

### 5.1. `MQ-MOC-06` – Xin phép vào Khu rừng 2 *(cũ: MQ-MOC-03)*
- **Vị trí:** 5 – Cổng và Tòa thành chính Mộc Thành.
- **Điều kiện mở khóa:** Hoàn thành `MQ-MOC-05` và có `thu_gioi_thieu` (`quest.mq_moc_05.done`, `moc.letter.received`).
- **Mục tiêu:** Đưa thư giới thiệu cho lính canh → chờ lính canh xác nhận vào thành → gặp Chủ thành → xin phép vào Khu rừng 2 → chấp nhận nhiệm vụ giải quyết vấn đề Mộc Hươu.
- **Phần thưởng / mở khóa:** 100 Vàng, 250 XP, cờ `moc.forest2.unlocked`.

### 5.2. Chuỗi điều tra & dựng tế đàn Mộc Hươu (`MQ-MOC-07A` → `MQ-MOC-07E`) *(cũ: MQ-MOC-04A..E)*
- **`MQ-MOC-07A` – Truy tìm dấu vết Mộc Hươu:** Tìm đủ 3 dấu vết trong Khu rừng 2 (dấu chân lớn, vết cào thân cây, dấu vết năng lượng Mộc).
- **`MQ-MOC-07C` – Thu thập thảo dược thanh tẩy:** Nhận từ Người phụ trách nghi lễ tại Mộc Thành → thu thập 3 Nhánh Thanh Diệp & 2 Hoa Nguyệt Lộ trong Khu rừng 2.
- **`MQ-MOC-07D` – Săn sinh vật mang năng lượng tha hóa:** Đánh bại 3 Sói Rễ Cây (3 Mảnh Rễ Tha Hóa) & 2 Bọ Giáp Mộc (2 Tinh Thể Sinh Trưởng) trong Khu rừng 2.
- **`MQ-MOC-07E` – Chế tác lễ vật Mộc:** Mở sau khi hoàn thành `07C` và `07D` → giao nguyên liệu cho Người phụ trách nghi lễ nhận **Lễ Vật Mộc**.
- **`MQ-MOC-07B` – Dựng tế đàn:** Mang **Lễ Vật Mộc** (từ `07E`) đến khu vực tế đàn trong Khu rừng 2 để dựng và kích hoạt tế đàn.

### 5.3. Triệu hiện, đối đầu Mộc Hươu & nhận Chìa khóa (`MQ-MOC-08` → `MQ-MOC-10`) *(cũ: MQ-MOC-05..07)*
- **`MQ-MOC-08` – Triệu hiện Mộc Hươu:** Tự kích hoạt khi `MQ-MOC-07A` và `MQ-MOC-07B` cùng hoàn thành → Boss Mộc Hươu xuất hiện tại đấu trường (7 → 8).
- **`MQ-MOC-09` – Đối đầu Mộc Hươu:** Đánh bại Boss Mộc Hươu tại đấu trường Boss (8) và quay về Mộc Thành.
- **`MQ-MOC-10` – Nhận Mảnh chìa khóa Mộc:** Báo cáo với Chủ thành tại Mộc Thành → nhận **Mảnh chìa khóa Mộc**, mở đường sang khu vực nguyên tố tiếp theo.

### 5.4. Side Quest tại Mộc Thành & Khu rừng 2
- **`SQ-MOC-06` – Thu thập hạt giống rừng:** Nhận từ Người giữ vườn tại rìa Khu rừng 2 (sau `MQ-MOC-06`) → thu thập 5 hạt giống cây bản địa.
- **`SQ-MOC-08` – Dụng cụ bị bỏ quên:** Nhận từ Thợ mộc tại Mộc Thành (sau khi vào thành) → tìm 3 dụng cụ bị bỏ quên.

---

## 6. Bảng ánh xạ mã Quest & Trạng thái triển khai trong Project

| Mã chuẩn v3 | Mã cũ (v2) | File `.tres` trong Project | Điều kiện mở khóa hiện tại (`require_flags`) | Trạng thái |
| :--- | :--- | :--- | :--- | :--- |
| `sq_moc_01` | `sq_moc_01` | `resources/quests/moc/sq_moc_01.tres` | `["moc.ambush.seen"]` | Đã triển khai |
| `mq_moc_01` | `mq_moc_01` | `resources/quests/moc/mq_moc_01.tres` | `["quest.sq_moc_01.done"]` | Đã triển khai |
| `sq_moc_02` | `sq_moc_fishing` | `resources/quests/moc/sq_moc_02.tres` | Mở tự do tại Hồ (Lão Ngư Dân) | Đã triển khai |
| `mq_moc_02` | *(mới ở v3)* | `resources/quests/moc/mq_moc_02.tres` | `["quest.mq_moc_01.done"]` (hoàn thành 2/3 SQ rồi báo Trưởng làng) | Đã triển khai |
| `sq_moc_03` / `04` / `05` | *(mới ở v3)* | `sq_moc_03.tres`, `sq_moc_04.tres`, `sq_moc_05.tres` | `["moc.trial.unlocked"]` (Thợ Thủ Công / Tráng Đinh / Thợ Mộc) | Đã triển khai |
| `mq_moc_03a` | `mq_moc_01a` | `resources/quests/moc/mq_moc_03a.tres` | `["quest.mq_moc_02.done"]` | Đã triển khai |
| `mq_moc_03b` | `mq_moc_01b` | `resources/quests/moc/mq_moc_03b.tres` | `["quest.mq_moc_03a.done"]` | Đã triển khai |
| `mq_moc_04` | `mq_moc_02` | `resources/quests/moc/mq_moc_04.tres` | `["quest.mq_moc_03a.done", "quest.mq_moc_03b.done"]` | Đã triển khai |
| `mq_moc_05` | *(gộp trong `mq_moc_02`)* | `resources/quests/moc/mq_moc_05.tres` | `["quest.mq_moc_04.done"]` (`auto_start = true`) | Đã triển khai |
| `mq_moc_06` | `mq_moc_03` | `resources/quests/moc/mq_moc_06.tres` | `["quest.mq_moc_05.done", "moc.letter.received"]` | Đã triển khai |
| `mq_moc_07a..e`, `08..10` | `mq_moc_04a..e`, `05..07` | *(chưa tạo)* | Sau `quest.mq_moc_06.done` | Chờ triển khai |
| `sq_moc_06`, `sq_moc_08` | `sq_moc_06`, `sq_moc_08` | *(chưa tạo)* | Sau khi vào Mộc Thành / Khu rừng 2 | Chờ triển khai |
