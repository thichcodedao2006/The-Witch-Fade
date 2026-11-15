# The Witch Fade – UI người chơi trong map & nhiệm vụ (v2)

Phong cách: dark fantasy trung cổ, nét vẽ mượt (không pixel) · Góc nhìn 2.5D top-down · Tiếng Việt · Bàn phím + chuột

## Thay đổi so với v1
- **Bố cục HUD mới:**
  - Góc trên trái: nhân vật (máu, mana, XP, hiệu ứng).
  - Góc trên phải: **minimap** tròn, có chữ B chỉ hướng Bắc, nút phóng to/thu nhỏ, phím M mở bản đồ lớn, tên khu vực.
  - Cạnh trái, giữa màn hình: bảng **theo dõi nhiệm vụ**.
  - Góc phải dưới: **thông báo vật phẩm** xếp chồng từ dưới lên (vật phẩm, tiền, tinh thể mana, điểm nghỉ, XP).
- **Đã bỏ hoàn toàn bình máu và bình mana:** không còn ô bình, phím Z/X, icon bình hay phần thưởng bình.
- **Top-down:** người chơi luôn ở giữa màn hình, nhân vật nhìn từ trên xuống.
- **Kẻ địch:** chỉ còn thanh máu cơ bản 56×7 trên đầu, không tên, không huy hiệu khắc chế.
- **Hiệu ứng trừ điểm cho cả người chơi và quái:** số nổi 5 màu, nháy trắng khi trúng đòn, tia va chạm 3 khung, thanh máu tụt trễ.
- **Nhật ký nhiệm vụ:** bỏ khối điều kiện mở boss. Thông tin này chỉ hiện khi điều kiện hoàn thành, phần hiển thị và logic làm sau.

## Cấu trúc thư mục
```
UI/
├── 00_Preview/                 4 màn xem trước 1920×1080 + 2 bảng sprite có tên file
├── 01_HUD/
│   ├── 01_KhungNhanVat         khung chân dung, huy hiệu cấp
│   ├── 02_ThanhChiSo           khung + phần lấp đầy Máu / Mana / XP, thanh trễ
│   ├── 03_HieuUng              ô hiệu ứng trạng thái
│   ├── 04_ThanhKyNang          nền, ô đánh thường / kỹ năng / tuyệt kỹ, hồi chiêu, icon kỹ năng, né
│   ├── 05_GiaoKeo_Tien         ấn giao kèo, vòng tiến độ, khung tiền
│   ├── 06_TuongTac             khung prompt, phím, dấu ! ? trên NPC, dấu mục tiêu
│   ├── 07_KeDich               thanh máu địch (Frame, Fill, Lag)
│   ├── 08_ThongBao             toast vật phẩm / giao kèo, điểm nghỉ, banner khu vực, ấn thực thể
│   ├── 09_Boss                 thanh máu boss, vạch giai đoạn, thanh giáp
│   ├── 10_HieuUngManHinh       viền đỏ máu thấp, FX_HitSpark_01–03
│   ├── 11_Minimap              khung, mặt nạ tròn, nền, chữ Bắc, nút +/−, nhãn khu vực, icon trên bản đồ
│   └── 12_SoSatThuong          5 dải số sát thương 0–9, −, +
├── 02_Quest/
│   ├── 01_KhungSo · 02_DanhSach · 03_ChiTiet · 04_Nut · 05_TheoDoiHUD · 06_ThongBao
├── 03_Icons/                   27 icon: SVG + PNG 72 px
└── 04_Fonts/                   Cormorant Garamond, Alegreya Sans (OFL)
```
Tên file: `[Màn]_[Nhóm]_[Tên]_[TrạngThái].png`. Sprite không chứa chữ (trừ dải số sát thương); chữ do engine vẽ.

## Kích thước & cách dùng
- Thiết kế ở 1280×720, xuất 1.5× (khớp 1920×1080).
- Minimap: đặt ảnh bản đồ khu vực dưới `HUD_Minimap_Mask` (vùng trắng = vùng hiện), phủ `HUD_Minimap_Frame` lên trên. Bản đồ cuộn theo người chơi; `HUD_Minimap_Icon_Player` luôn ở tâm.
- Thông báo góc phải dưới: tối đa 4 thông báo, mới nhất ở dưới cùng, mỗi cái hiện 3–4 giây rồi mờ dần. Thông báo giao kèo dùng khung tím.
- Thanh máu địch chỉ hiện sau khi địch bị đánh trúng; tự ẩn sau 3 giây không giao tranh.
- Số sát thương bay lên khoảng 24 px và mờ dần trong khoảng 0,6 giây: trắng kem (thường), xanh (khắc chế), vàng cỡ lớn (chí mạng), đỏ (người chơi mất máu), xanh lá (hồi máu từ kỹ năng hoặc điểm nghỉ).
- Khung 9-slice: lề cắt 24 px. Sprite phát sáng có lề trong suốt, căn tâm khi đặt.

## Màu & chữ
Nền #0F0D0B / #17130F, viền gỗ #4B3324, đồng thau #9A7B58, ánh lửa #EBC27A, chữ #E4D6A9.
Máu #C2483C · Mana #4F8FE0 · XP #C9A43C · Giao kèo #B8406A (chỉ cho giao kèo) · Mộc #8ECA3C.
Tiêu đề: Cormorant Garamond Bold · Nội dung, số: Alegreya Sans.

## Quyết định thiết kế đang áp dụng
Thanh kỹ năng 5 ô (đánh thường + 3 kỹ năng + tuyệt kỹ) · né (Space) là chỉ báo riêng · không có bình máu/mana · không mốc phạt giao kèo · chỉ lưu tại điểm nghỉ · không trang bị (Sổ phù thủy 6 tab) · thái độ NPC chỉ qua lời thoại.

## Lưu ý
Tên nhiệm vụ, NPC, kỹ năng và lời thoại trong ảnh xem trước là nội dung mẫu. Cảnh làng top-down chỉ để minh hoạ, không thuộc bộ sprite.
