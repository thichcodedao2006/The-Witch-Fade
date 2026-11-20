# Skill

# **Hệ thống Skill – Chapter 1: Khu Mộc**

## **1\. Ngữ cảnh Chapter 1 – Mộc Thành**

| Hạng mục | Hệ quả cho thiết kế skill |
| :---- | :---- |
| Thể loại | Skill phải có tín hiệu rõ, thời điểm và vị trí quan trọng hơn chỉ số |
| Nhân vật | Bắt đầu với bộ skill yếu, hồi phục dần; skill mạnh nên có cái giá |
| Ngũ hành | Hai hệ bổ trợ nhau: Mộc giữ địch, Hỏa kết liễu |
| Tương sinh / khắc | Mộc sinh Hỏa thành cơ chế combo chính của chương (phản ứng Bùng Cháy → Cháy Lan) |
| Môi trường | Dây leo, cỏ khô có thể đốt để mở đường nhánh (R); Cháy Lan lan được sang chúng |
| Enemy | Cần skill chống bay, chống triệu hồi và phạt cửa sổ lộ lõi |
| Rương kỹ năng | Rương ở Mộc Thành chỉ ra skill Mộc; tối thượng Hỏa để dành cho Hỏa Thành |
| Phạm vi demo | Hỏa (khởi đầu) \+ Mộc (mở khóa) là đúng giới hạn 2 hệ |

Hỏa là “Tàn Hỏa” — phần sức mạnh cũ chưa bị tước hết — vì nó kể được câu chuyện mất sức mạnh và cho người chơi một bộ đòn đánh ngay từ đầu.

## **2\. Khung hệ thống skill**

Mỗi skill được mô tả bằng cùng một bộ trường, giống cách Pokémon gắn mỗi chiêu với Hệ, Loại, Power, PP và hiệu ứng phụ. Khung này dùng chung cho cả 5 hệ, nên Kim, Thủy, Thổ sau này chỉ cần điền bảng.

### **2.1 Giải phẫu một skill**

| Trường | Ý nghĩa | Tương đương Pokémon |
| :---- | :---- | :---- |
| Mã / Tên | Ví dụ MOC-02 Rễ Trói | Tên chiêu |
| Nguyên tố | Kim / Mộc / Thủy / Hỏa / Thổ | Type |
| Loại | 6 loại ở mục 2.2 | Physical / Special / Status |
| Hình dạng & tầm | Đạn, nón, đường thẳng, vòng tròn trên đất, quanh bản thân; tầm tính bằng mét | Single / Spread target |
| Power | Sát thương cơ sở khi Sát thương phép \= 100 | Power |
| Mana | Chi phí mỗi lần dùng | PP (nhưng hồi được) |
| Hồi chiêu (CD) | Giây | — |
| Thời gian thi triển | Giây; khóa di chuyển hay không | Priority |
| Khống chế | Trói, Chậm, kéo, rơi… — chức năng của skill, có ngay từ Lv1 (mục 2.5) | Secondary effect |
| Trạng thái | Gai, Ký Sinh, Thiêu đốt… — chỉ một số skill có, và chỉ ở Lv2 (mục 2.5) | Secondary effect |
| Tag | Thẻ để combo đọc: Rễ, Gai, Đốt, Bẫy, Bay… | — |
| Nguồn | Cây kỹ năng, nhiệm vụ, hoặc Rương kỹ năng (SC) | TM / Move Tutor |
| Cấp | Lv1 → Lv2 qua ô Tăng cấp. Tối thượng chỉ có Lv2 | — |

### **2.2 Sáu loại skill**

| Loại | Vai trò | Mana | CD | Power (mỗi lần dùng) | Khống chế tối đa |
| :---- | :---- | :---- | :---- | :---- | :---- |
| Đòn nền | Đánh thường, đổi theo nguyên tố chủ đạo | 0 | 0 | 20–30 mỗi hit | Hiệu ứng nhỏ, tỉ lệ thấp |
| Tấn công | Gây sát thương chính | 10–25 | 3–8 s | 60–180 | Làm chậm ngắn |
| Khống chế | Trói, làm chậm, ngủ, giam | 15–25 | 8–14 s | 30–80 | 1,5–2,5 s |
| Bẫy / Vùng | Đặt trước, kích hoạt khi địch đi vào | 10–20 | 6–10 s | 40–100 (hoặc DoT) | 2 s |
| Hỗ trợ / Cơ động | Khiên, hồi máu, lướt, buff | 15–25 | 8–16 s | 0–60 | — |
| Tối thượng | Một đòn quyết định cả trận, có cái giá | 40–60 | 45–90 s | 200–320 | 2–3 s |

**Bộ skill mỗi hệ:** 1 đòn nền \+ 3 skill thường (trong cây kỹ năng) \+ 1 tối thượng (ngoài cây).  
**Thanh skill (loadout):** 1 đòn nền \+ 3 ô skill \+ 1 ô Tối thượng \+ lướt vô hệ. Người chơi được xếp skill của nhiều hệ vào cùng thanh. Ô Tối thượng mở sau mini-boss. **Nguyên tố chủ đạo** đổi tại điểm nghỉ (H) và quyết định đòn nền.

### **2.3 Công thức sát thương**

v1 để trống mục này. Công thức tạm, suy ra từ các giả định v1 đang dùng (“Sát thương phép 100, địch 0 Thủ”) **\[Đề xuất — cần chốt\]**:  
Sát thương \= Power × (Sát thương phép / 100\) × Hệ số nguyên tố × (1 \+ tổng % tăng) × (1 − % giảm do Thủ)  
“Tổng % tăng” gồm ô Sức mạnh (mục 3), Gai (+5%/tầng), Hỏa Ấn, Hỏa Tốc (+15%)… cộng với nhau trước khi nhân.

### **2.4 Hệ số nguyên tố** 

GDD nói tương khắc chỉ “tạo lợi thế, không bảo đảm thắng”, nên biên độ nhỏ hơn nhiều so với x2 / x0,5 của Pokémon.

| Quan hệ skill → mục tiêu | Hệ số sát thương | Thời gian khống chế | Ví dụ |
| :---- | :---- | :---- | :---- |
| Khắc (skill khắc hệ địch) | x1,25 | \+25% | Hỏa → Thợ săn giáp Kim |
| Trung tính | x1,0 | 100% | Hỏa → Côn Trùng (Mộc) |
| Cùng hệ | x0,9 | 100% | Mộc → Thảo Mộc Biến Dị |
| Bị khắc (địch khắc hệ skill) | x0,8 | −25% | Mộc → địch hệ Kim |

Cùng hệ chỉ giảm sát thương, không giảm khống chế: skill Mộc vẫn trói tốt quái Mộc, nhưng sát thương chính nên đến từ Hỏa.

### **2.5 Khống chế và trạng thái**

v2 tách hiệu ứng trên địch thành hai nhóm:

* **Khống chế** — chức năng chính của skill (Trói, Chậm, kéo, làm rơi). Có ngay từ Lv1. **Không** làm mồi cho phản ứng.  
* **Trạng thái** — dấu đọng lại trên địch, làm **mồi** cho phản ứng giữa các hệ (mục 2.6). **Không phải skill nào cũng gây trạng thái.** Skill thường chỉ gây trạng thái khi lên **Lv2**, và chỉ những skill được chỉ định ở mục 4–5. Đòn nền giữ hiệu ứng tỉ lệ thấp như v1; tối thượng (luôn Lv2) có trạng thái riêng.

Mỗi hệ có 2/3 skill thường được trạng thái ở Lv2; skill còn lại tập trung vào chức năng (sát thương, kéo, cơ động).

| Tên | Nhóm | Hệ | Tác dụng | Cộng dồn | Boss | Nguồn trong v2 |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| Trói | Khống chế | Mộc | Không di chuyển, vẫn tấn công tại chỗ | Không; miễn 3 s sau khi hết | Miễn, đổi thành Chậm 30% | Rễ Trói, Rừng Gai Trỗi Dậy |
| Làm chậm | Khống chế | Mộc | −20% đến −40% tốc độ di chuyển | Lấy giá trị cao nhất | Giảm một nửa | Roi Dây Leo, Bãi Gai |
| Gai | Trạng thái (mồi) | Mộc | Mỗi tầng: địch nhận \+5% sát thương; nhiên liệu cho Bùng Cháy | 3 tầng, 6 s | Có tác dụng | Lá Phi Đao (20%), Bãi Gai Lv2, Rừng Gai Trỗi Dậy |
| Ký Sinh | Trạng thái (mồi) | Mộc | 8 sát thương/giây trong 6 s, hồi cho người chơi 50% lượng đó | Không, làm mới | Có tác dụng | Rễ Trói Lv2 |
| Thiêu đốt | Trạng thái (mồi) | Hỏa | 6 sát thương/giây mỗi tầng trong 4 s; địch gây −10% sát thương | 3 tầng | Có tác dụng | Tàn Lửa (15%), Phóng Hỏa Lv2, Lốc Lửa Lv2, Hỏa Ngục Bùng Nổ, Cháy Lan |
| Hỏa Ấn | Trạng thái | Hỏa | Đạt khi Thiêu đốt đủ 3 tầng; đòn Hỏa kế tiếp \+25% và tiêu ấn | 1 | Có tác dụng | Từ Thiêu đốt |
| Cháy Lan | Trạng thái phức hợp | Mộc \+ Hỏa | Mục 2.6 | — | Có tác dụng | Phản ứng Bùng Cháy |
| Ngủ | Khống chế | Mộc | Đứng yên tối đa 2,5 s, tỉnh khi nhận đòn; đòn đánh thức \+30% | Không | Miễn | Không còn skill nào trong v2 (để dành) |

### **2.6 Phản ứng trạng thái**

Tương sinh và tương khắc không cộng sát thương thụ động. Chúng là **phản ứng**: hệ A để lại **trạng thái mồi** trên địch, **skill** của hệ B đánh trúng thì kích hoạt — tiêu mồi, gây hiệu ứng tức thì, rồi có thể để lại **trạng thái phức hợp**.

| Quy tắc | Giá trị |
| :---- | :---- |
| Ai kích hoạt được | Chỉ skill thường và tối thượng. Đòn nền không kích hoạt. Skill vận (Phóng Hỏa) chỉ kích hoạt ở nhịp đầu. |
| Skill kích hoạt có cần Lv2? | Không. Mồi cần trạng thái (Lv2); đòn kích hoạt chỉ cần đúng hệ. |
| Hồi phản ứng | 3 s mỗi mục tiêu |
| Trạng thái phức hợp | Tối đa 1 trên mỗi mục tiêu; cái mới thay cái cũ |
| Hai loại quan hệ | Tương sinh → **Cộng hưởng** (khuếch đại, lan). Tương khắc → **Triệt tiêu** (xóa trạng thái, đổi lấy lợi thế chiến thuật) |

| Hệ | Trạng thái mồi |
| :---- | :---- |
| Mộc | Gai, Ký Sinh |
| Hỏa | Thiêu đốt |
| Thổ | Choáng |
| Kim | Vỡ giáp |
| Thủy | Ướt |

### **Bùng Cháy → Cháy Lan (Mộc sinh Hỏa) — có trong demo**

**Kích hoạt:** skill Hỏa trúng địch đang có Gai hoặc Ký Sinh.  
**1\. Bùng Cháy (tức thì):** tiêu toàn bộ mồi Mộc, nổ vòng 2,5 m, Power 50 \+ 25 mỗi tầng Gai bị tiêu.  
**2\. Cháy Lan (trạng thái phức hợp) \[Đề xuất\]:** mọi địch trúng vụ nổ nhận Cháy Lan.

| Thuộc tính | Giá trị |
| :---- | :---- |
| Thời gian | 4 s |
| Tác dụng | Tính là Thiêu đốt 2 tầng (12 sát thương/giây, địch −10% sát thương); cộng dồn tiếp được tới Hỏa Ấn |
| Lan | Mỗi 1 s lan sang 1 địch gần nhất trong 3 m chưa có Cháy Lan; địch đó nhận Thiêu đốt 2 tầng |
| Chuỗi | Nếu địch bị lan đang có mồi Mộc và hết hồi phản ứng → nó cũng Bùng Cháy và nhận Cháy Lan |
| Giới hạn | Tối đa 3 lần lan mỗi chuỗi (Tinh hoa Hỏa: 4\) |
| Môi trường | Lan sang cỏ khô, dây leo, vùng rễ trong 3 m → đốt cháy (mở đường nhánh R, đốt vùng rễ của Thủ Lĩnh Rễ Cây) |
| Boss | Có tác dụng; Bùng Cháy vào lõi lộ ra x2 |

### **Bảng phản ứng đầy đủ (sau demo) \[Đề xuất\]**

**Cộng hưởng (tương sinh):**

| Phản ứng | Mồi (hệ A) | Kích hoạt (hệ B) | Hiệu ứng tức thì | Trạng thái phức hợp | Chapter |
| :---- | :---- | :---- | :---- | :---- | :---- |
| Bùng Cháy (Mộc sinh Hỏa) | Gai, Ký Sinh | Skill Hỏa | Nổ vòng 2,5 m: Power 50 \+ 25 mỗi tầng Gai | Cháy Lan | Ch.1 |
| Tro Tàn (Hỏa sinh Thổ) | Thiêu đốt | Skill Thổ | Đá nguội thành lớp giáp cho người chơi | Hóa Than: địch −20% tốc độ đánh 4 s | Sau |
| Quặng Kết (Thổ sinh Kim) | Choáng | Skill Kim | Đòn Kim xuyên 100% thủ | Kết Tinh: đòn tiếp theo chắc chắn chí mạng | Sau |
| Ngưng Tụ (Kim sinh Thủy) | Vỡ giáp | Skill Thủy | Hồi Mana cho người chơi | Rỉ Sét: Vỡ giáp kéo dài gấp đôi | Sau |
| Nảy Mầm (Thủy sinh Mộc) | Ướt | Skill Mộc | Trói lâu gấp đôi | Bám Rễ: Trói lan sang 1 địch gần (≤ 3 m) | Sau |

**Triệt tiêu (tương khắc):**

| Phản ứng | Mồi | Kích hoạt (hệ khắc) | Hiệu ứng |
| :---- | :---- | :---- | :---- |
| Hơi Nước | Thiêu đốt | Thủy | Xóa Thiêu đốt; mây hơi 3 m trong 3 s, địch bên trong trượt 30% đòn. Dùng được để tự dập lửa |
| Nung Chảy | Vỡ giáp | Hỏa | Xóa Vỡ giáp; địch −30% Thủ trong 4 s |
| Chặt Đứt | Gai, Ký Sinh (và giải Trói) | Kim | Giải Trói; mỗi Gai bị tiêu gây 30 sát thương |
| Rễ Xuyên Đá | Choáng | Mộc | Choáng \+1 s, sau đó Chậm 30% 2 s |
| Bùn Lầy | Ướt | Thổ | Xóa Ướt; vùng bùn 2 m, Chậm 50% 3 s |

Gợi ý enemy: Thợ săn Tòa dị giáo (Kim) dùng **Chặt Đứt** để tự giải Trói — dạy người chơi rằng Mộc yếu trước Kim.  
Không thêm tài nguyên mới: mọi skill chỉ dùng Mana và hồi chiêu, đúng nguyên tắc tách hệ thống ở Mục 10 của GDD. Mốc tham chiếu cấp 1: Mana tối đa 100, hồi 4 Mana/giây.

## **3\. Cây kỹ năng**

### **3.1 Ba loại ô**

| Loại ô | Tác dụng | Chi phí |
| :---- | :---- | :---- |
| Sức mạnh (I, II, III) | \+8% sát thương mọi skill và đòn nền của hệ đó (cộng dồn kiểu cộng, tối đa \+24%). Ô III thêm một Tinh hoa riêng của hệ. \[Đề xuất\] | 1 điểm |
| Mở khóa | Mở skill ở Lv1 | 1 điểm |
| Tăng cấp | Đưa skill từ Lv1 lên Lv2. Cần đã mở khóa skill đó | 1 điểm |

**Quy tắc Lv2 \[Đề xuất\]:** tăng số (khoảng \+20% Power, hoặc giảm CD, hoặc tăng tầm/thời gian) **và** thêm đúng 1 điểm mới — với 2/3 skill của mỗi hệ, điểm mới đó là một **trạng thái**. Không đổi vai trò, không có biến thể để chọn.

### **3.2 Bố cục cây (dùng chung cho cả 5 hệ)**

Điều kiện tầng tính theo số điểm đã đầu tư vào cây của hệ đó (skill nhận miễn phí không tính). Mỗi cây 9 ô.

| Tầng | Điều kiện | Các ô |
| :---- | :---- | :---- |
| 1 | — | Mở khóa S1 · Tăng cấp S1 (cần S1) · Sức mạnh I |
| 2 | ≥ 1 điểm trong hệ | Mở khóa S2 · Mở khóa S3 |
| 3 | ≥ 3 điểm trong hệ | Tăng cấp S2 · Tăng cấp S3 · Sức mạnh II |
| 4 | ≥ 5 điểm trong hệ | Sức mạnh III (+ Tinh hoa) |

### **3.3 Tinh hoa (ô Sức mạnh III) \[Đề xuất\]**

| Hệ | Tinh hoa | Lý do |
| :---- | :---- | :---- |
| Mộc | Thời gian mọi trạng thái và khống chế Mộc \+20% (vẫn tuân trần khống chế ở mục 2.2) | Mộc là hệ giữ địch, làm mồi |
| Hỏa | Cháy Lan lan tối đa 4 lần thay vì 3 | Hỏa là hệ kết liễu, dọn đám đông |

Chapter 1: ô Sức mạnh III của Hỏa **khóa tới Hỏa Thành** — ngọn lửa cũ chưa hồi phục hết.

### **3.4 Rương kỹ năng và tối thượng**

* Tối thượng chỉ có một bảng chỉ số, là **Lv2**. Không có ô trong cây, không nâng cấp thêm.  
* Rương SC của một hệ quay trong nhóm: tối thượng của hệ \+ skill thường của hệ mà người chơi chưa mở. Ra skill thường → mở ở **Lv1**, không tốn điểm. Ra tối thượng → nhận ở **Lv2**.  
* **Bảo đảm:** rương SC đầu tiên của mỗi hệ luôn ra tối thượng — demo chỉ có 1 rương SC và ô Tối thượng mở ngay trước đó.  
* Các lần quay sau: tối thượng 40%, phần còn lại chia đều cho skill thường chưa có **\[Đề xuất\]**. Hiện tỉ lệ trong UI rương.

## **4\. Hệ Lá (Mộc) – “Gieo rồi gặt”**

Mộc có 5 skill: đòn nền, 3 skill trong cây, 1 tối thượng từ rương SC vườn cổ. Nhịp chơi: đặt bẫy và rễ trước, chồng Gai và Ký Sinh lên địch, rồi để Hỏa kích nổ. Roi Dây Leo là skill “chức năng”: không gây trạng thái, chuyên kéo quái bay và giữ khoảng cách.

| Mã | Tên | Vị trí | Loại | Lv1 | Lv2 | Trạng thái ở Lv2 |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| MOC-00 | Lá Phi Đao (Razor Leaf) | Đòn nền, mở cùng hệ Mộc | Đòn nền | Quạt 3 lá, 7 m, 0,6 s/lần · 3 × 9 · Mana 0 · 20% đặt 1 Gai mỗi loạt | — (tăng qua ô Sức mạnh) | — |
| MOC-02 | Rễ Trói (Grass Knot) | S1 — miễn phí từ nhiệm vụ | Khống chế | Vòng 2 m trên đất, tầm 8 m, trễ 0,6 s có vòng báo · Power 40 · Mana 20 · CD 10 s · Trói 1,5 s | Vòng 2,5 m · Trói 1,8 s · CD 9 s \[Đề xuất\] | **Ký Sinh** — rễ hút sinh lực |
| MOC-01 | Roi Dây Leo (Vine Whip) | S2 | Tấn công | Đường thẳng 6 m · 70 · 10 · 3 s · Chậm 25% 1,5 s; trúng địch đang bay thì kéo xuống đất 1 s | Power 85 · kéo địch về phía mình 2 m \[Đề xuất\] | Không |
| MOC-04 | Bãi Gai (Spikes) | S3 | Bẫy / Vùng | Đặt vòng 1,5 m, tối đa 2 bãi, tồn tại 20 s · 50 · 15 · 6 s · Chậm 40% 2 s | Power 60 · tối đa 3 bãi \[Đề xuất\] | **2 Gai** mỗi lần kích hoạt |
| MOC-09 | Rừng Gai Trỗi Dậy (Frenzy Plant) | Tối thượng — rương SC vườn cổ | Tối thượng | — | Đường 10 × 2 m, trễ 0,5 s · 240 · 50 · 60 s · Trói 2 s · cái giá: đứng yên 1 s sau khi dùng | **3 Gai** |

**Phần thưởng tha boss Cổ Thụ \[Đề xuất\]:** ô Sức mạnh đặc biệt **Trái Tim Cổ Thụ**, gắn vào cây Mộc, không tốn điểm: \+8% sát thương Mộc (vượt trần \+24%) và khi Trói trên một địch kết thúc, người chơi hồi 2% máu. Đúng yêu cầu “tha boss phải có phần thưởng thay thế” của GDD. Giết boss: XP \+ năng lượng giao kèo như bình thường.  
**Skill Mộc của v1 không còn trong bộ skill:** MOC-03 Hạt Ký Sinh (trạng thái Ký Sinh chuyển sang Rễ Trói Lv2), MOC-05 Khiên Gai, MOC-06 Bước Rễ (trùng lướt vô hệ), MOC-07 Bào Tử Ru Ngủ, MOC-08 Quang Hợp, MOC-10 Trái Tim Cổ Thụ (thành ô Sức mạnh ở trên). VFX đã làm của các skill này được **giữ nguyên** để tái dùng (enemy, boss, nội dung sau).  
**Mộc ngoài combat:** Roi Dây Leo móc vào cành đánh dấu để đu ngang khe, Rễ Trói giữ cầu gỗ đang sập. Hai tương tác này giúp đường nhánh (R) có dấu hiệu thị giác như LDD yêu cầu; có thể bỏ nếu thiếu thời gian.

## **5\. Hệ Lửa (Hỏa) – “Tàn Hỏa”**

Hỏa có 5 skill: đòn nền, 3 skill trong cây, 1 tối thượng trong rương Hỏa Thành. Nhịp chơi: áp sát, chồng Thiêu đốt lên 3 tầng để có Hỏa Ấn, rồi dồn đòn; hoặc làm ngòi nổ cho mồi Mộc. Hỏa Tốc là skill “chức năng”: không gây trạng thái, chuyên cơ động. Mọi skill Hỏa mạnh đều có cái giá rõ ràng, theo trụ “Power at a Price”.

| Mã | Tên | Vị trí | Loại | Lv1 | Lv2 | Trạng thái ở Lv2 |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| HOA-00 | Tàn Lửa (Ember) | Đòn nền, có từ đầu | Đòn nền | Cầu lửa 6 m, 0,7 s/lần · 32 · Mana 0 · 15% Thiêu đốt 1 tầng | — | — |
| HOA-01 | Phóng Hỏa (Flamethrower) | S1 — có từ đầu | Tấn công (vận) | Nón 4 m, giữ tối đa 1,5 s, đi chậm 50% · 6 nhịp × 22 · 6 Mana/nhịp · CD 5 s | 6 nhịp × 26 · không bị chậm khi vận \[Đề xuất\] | **Thiêu đốt**: cứ 2 nhịp \+1 tầng |
| HOA-02 | Hỏa Tốc (Flame Charge) | S2 | Cơ động | Lao 5 m, xuyên địch · 45 · 15 · 8 s · vệt lửa 3 s gây 10/giây \[Đề xuất\]; skill kế tiếp \+15% | Power 55 · 2 lần sạc \[Đề xuất\] | Không |
| HOA-03 | Lốc Lửa (Fire Spin) | S3 | Khống chế | Tường lửa vòng 2,5 m, tầm 7 m, 3 s · 20/giây bên trong · 20 · 12 s · địch băng qua tường nhận 40; quái bay chạm tường bị rơi | Tồn tại 4 s \[Đề xuất\] | **2 Thiêu đốt** khi băng qua tường |
| HOA-07 | Hỏa Ngục Bùng Nổ (Blast Burn) | Tối thượng — rương Hỏa Thành | Tối thượng | — | Chuỗi nổ nối tiếp theo đường 12 m · 300 · 55 · 70 s · cái giá: kiệt sức 2 s, không thi triển được | **3 Thiêu đốt** (đủ Hỏa Ấn) |

**Quy tắc kích nổ Bùng Cháy:** đòn nền Tàn Lửa không kích nổ, để người chơi phải chủ động dùng skill. Phóng Hỏa chỉ kích nổ ở nhịp đầu tiên. Skill Hỏa ở Lv1 vẫn kích nổ được.  
**Skill Hỏa của v1 không còn trong bộ skill:** HOA-04 Ma Trơi, HOA-05 Bộc Phá, HOA-06 Quá Nhiệt, HOA-08 Thiêu Thân. Giữ VFX và ý tưởng để dùng cho kẻ địch, boss Hỏa Thành hoặc nội dung sau.  
**Hỏa ngoài combat:** đốt dây leo và cỏ khô chắn đường nhánh (R), đốt tổ Côn Trùng để ngăn quái hồi sinh. Gợi ý kể chuyện: người canh rừng phản ứng nếu người chơi đốt cây gần làng — không đổi Bad Karma, chỉ đổi lời thoại.

## **6\. Tiến trình, cân bằng và phạm vi demo**

### **6.1 Mở khóa theo lộ trình Mộc Thành**

Lộ trình lấy theo LDD (S → E1 → R/C1 → N → E2 → M → SC → G → B). Mỗi điểm dạy một điều.

| Điểm trên map | Người chơi có | Thứ được dạy |
| :---- | :---- | :---- |
| S – Cổng rừng | Tàn Lửa, Phóng Hỏa Lv1 | Bắn, vận lửa |
| E1 – Đường rễ | \+1 điểm kỹ năng; gợi ý: Phóng Hỏa Lv2 hoặc Hỏa Tốc | Đọc hoạt ảnh kéo rễ của Thảo Mộc, né trói; Thiêu đốt (nếu lên Lv2) |
| R/C1 – Đường phụ | Dây leo khô chắn lối | Dùng lửa mở đường nhánh |
| N – Thợ săn / người canh rừng | Nhiệm vụ “Hạt giống đầu tiên” mở hệ Mộc: Lá Phi Đao, Rễ Trói Lv1 \+ 1 điểm kỹ năng thưởng, NPC gợi ý nâng Rễ Trói Lv2 \[Đề xuất\] | Trói \+ Ký Sinh rồi đốt \= Bùng Cháy → Cháy Lan (bài học chính của chương) |
| E2 – Vườn bị xâm chiếm | Mở tầng 2–3 của cả hai cây | Chống quái bay bằng Roi Dây Leo / Lốc Lửa |
| M – Thủ Lĩnh Rễ Cây | Mở ô Tối thượng | Cháy Lan đốt vùng rễ chặn lối, phạt sau đòn quét |
| SC – Vườn cổ | Rương SC lần đầu: Rừng Gai Trỗi Dậy (Lv2, bảo đảm) | Skill độc quyền từ khám phá |
| G → B – Cổ Thụ Thức Tỉnh | Giết: XP \+ năng lượng giao kèo · Tha: ô Trái Tim Cổ Thụ | Lựa chọn giết / tha có hệ quả |

### **6.2 Điểm kỹ năng**

Người chơi lên cấp 1 → 8 trong chương, nhận 7 điểm kỹ năng, cộng 1 điểm thưởng từ nhiệm vụ “Hạt giống đầu tiên” **\[Đề xuất\]** \= 8 điểm. Ô mua được: Mộc 8, Hỏa 7 (Sức mạnh III khóa) \= 15 ô, nên mua được khoảng một nửa và không ai max được một cây.

| Hướng đi | Mộc | Hỏa | Thanh skill gợi ý |
| :---- | :---- | :---- | :---- |
| Kẻ gieo bẫy — an toàn, sống dai, giết chậm | Rễ Trói Lv2, Sức mạnh I, Mở Bãi Gai, Bãi Gai Lv2, Sức mạnh II, Mở Roi Dây Leo (6) | Sức mạnh I, Phóng Hỏa Lv2 (2) | Rễ Trói · Bãi Gai · Phóng Hỏa |
| Ngọn đuốc — dồn mạnh, tốn Mana, dễ bị phản công | Rễ Trói Lv2, Sức mạnh I (2) | Phóng Hỏa Lv2, Sức mạnh I, Mở Hỏa Tốc, Mở Lốc Lửa, Hỏa Tốc Lv2, Lốc Lửa Lv2 (6) | Phóng Hỏa · Hỏa Tốc · Rễ Trói |

### **6.3 Đối ứng enemy Chapter 1**

| Enemy | Hệ | Máu (đề xuất) | Đặc tính với skill | Cách đánh gợi ý |
| :---- | :---- | :---- | :---- | :---- |
| Thảo Mộc Biến Dị | Mộc | 180 | Dễ cháy: Bùng Cháy \+20% | Trói cả nhóm, kích nổ bằng Phóng Hỏa, để Cháy Lan dọn con lẻ |
| Côn Trùng Thần Thoại | Mộc | 120 | Đang bay thì miễn Trói | Kéo xuống bằng Roi Dây Leo hoặc Lốc Lửa, phạt sau cú lao |
| Thợ săn Tòa dị giáo | Kim | 300 | Hỏa khắc Kim (x1,25); Kim khắc Mộc nên khống chế Mộc −25%; có thể dùng Chặt Đứt tự giải Trói | Dùng Hỏa làm sát thương chính |
| Thủ Lĩnh Rễ Cây (mini-boss) | Mộc | 1.500 | Kháng Trói 50%; vùng rễ của nó cháy được (cả bằng Cháy Lan) | Đốt rễ chặn lối, chồng Gai khi nó lộ sau đòn quét |
| Cổ Thụ Thức Tỉnh (boss) | Mộc | 4.000 | Miễn Trói / Ngủ, vẫn nhận Gai và Ký Sinh; Bùng Cháy vào lõi lộ ra x2 | Dọn sinh vật nhỏ bằng Lốc Lửa, giữ 3 Gai chờ lõi lộ |

Thợ săn không có trong bảng enemy Mộc Thành của LDD; GDD có nhắc “một loại thợ săn” trong phạm vi demo nên được giữ lại ở đây.  
**Kiểm tra nhanh con số** (cấp 1, Sát thương phép 100, địch 0 Thủ, chưa có ô Sức mạnh; nhóm 3 Thảo Mộc 180 máu, con thứ tư đứng cách 3 m):

| Bước | Sát thương mỗi Thảo Mộc trong vòng (cộng dồn) |
| :---- | :---- |
| Rễ Trói Lv2: 40 × 0,9 (cùng hệ), Trói \+ Ký Sinh | 36 |
| Phóng Hỏa Lv1 nhịp 1: 22, kích Bùng Cháy (50 \+ 25 × 0 Gai) × 1,2 \= 60 | 118 |
| Phóng Hỏa nhịp 2–4: 3 × 22 \= 66 | 184 ≥ 180 → chết sau \~1 s vận |
| Cháy Lan lan sang con thứ tư: Thiêu đốt 2 tầng, 12/giây × 4 s | Con thứ tư nhận 48 dù không bị trúng skill |
| So sánh: Rễ Trói Lv1 (không có mồi) \+ Phóng Hỏa đủ 6 nhịp | 36 \+ 132 \= 168 \< 180 → không chết, không lan |

Mana: 20 \+ 4 × 6 \= 44/100. Lv2 của skill làm mồi là thứ biến combo thành cú dọn đám đông — đúng ý “Lv2 mới gây trạng thái”. Chỉ dùng Tàn Lửa, hạ 1 Thảo Mộc mất khoảng 4 s.

### **6.4 Phạm vi demo**

| Mức ưu tiên | Nội dung |
| :---- | :---- |
| Bắt buộc | Tàn Lửa, Lá Phi Đao; Phóng Hỏa, Hỏa Tốc, Lốc Lửa, Rễ Trói, Roi Dây Leo, Bãi Gai (Lv1 \+ Lv2); cây kỹ năng với Sức mạnh I–II; Trói, Chậm, Gai, Ký Sinh, Thiêu đốt; Bùng Cháy \+ Cháy Lan |
| Nên có | Rừng Gai Trỗi Dậy (rương SC, Lv2); Sức mạnh III \+ Tinh hoa Mộc; ô Trái Tim Cổ Thụ khi tha boss; Cháy Lan đốt môi trường; Hỏa Ấn |
| Ngoài demo | Hỏa Ngục Bùng Nổ và rương Hỏa Thành; Tinh hoa Hỏa; các phản ứng khác ngoài Bùng Cháy/Cháy Lan; trạng thái của địch lên người chơi |

