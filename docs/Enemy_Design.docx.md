**ENEMY DESIGN**

*The Witch Fade*

# **1\. Tổng quan**

Tài liệu này tập hợp thiết kế enemy trong The Witch Fade, bao gồm enemy thường, mini-boss và boss ở các khu vực khác nhau. Mỗi khu vực có hệ sinh vật riêng, phù hợp với môi trường, cốt truyện và cơ chế gameplay tại đó. Hiện tại, tài liệu mới có nội dung cho khu vực Mộc Thành; các khu vực khác sẽ được bổ sung trong quá trình phát triển.

# **2\. Cấu trúc thiết kế enemy**

Mỗi enemy có thể được mô tả theo các mục sau:

* Tên enemy và phân loại: enemy thường, mini-boss hoặc boss.  
* Mô tả: ngoại hình, nguồn gốc hoặc vai trò trong khu vực.+-  
* Hành vi: cách phát hiện, tiếp cận và phản ứng với người chơi.  
* Kỹ năng: các kiểu tấn công, hiệu ứng hoặc khả năng đặc biệt.  
* Vai trò gameplay: thử thách mà enemy tạo ra cho người chơi.

# **3\. Mộc Thành**

Mộc Thành là khu vực rừng rậm có hệ sinh thái phong phú. Việc khai thác nguồn năng lượng dưới lòng đất đã phá vỡ cân bằng tự nhiên, khiến một số sinh vật trở nên hung hãn và khu rừng dần bị tha hóa.

## **3.1. Enemy thường**

### **Ong rừng**

Vai trò: Áp sát, gây áp lực theo đàn.

Hành vi và kỹ năng:

* Chủ động tấn công ngay khi phát hiện người chơi.  
* Bay nhanh, liên tục áp sát và gây sát thương bằng những cú đốt.  
* Có thể xuất hiện theo đàn nhỏ, buộc người chơi chú ý đến vị trí di chuyển.

### **Ong Tinh Anh (`elite_bee`)**

Vai trò: Cận vệ tinh nhuệ (Elite), kết hợp đốt áp sát mạnh và phóng độc tầm xa.

Ngoại hình & phân bổ:

* Kích thước lớn hơn (~1.45× Ong rừng), thân và cánh ánh tím tha hóa kèm hào quang tím nhẹ.
* Xuất hiện bảo vệ đỉnh Tầng 3 Rừng Mật Tây (2 con cùng 3 Ong thường) và rải rác trong 4 khoang Dungeon tổ Ong (6 con cùng Ong thường).

Hành vi và kỹ năng:

* Máu và phòng thủ cao hơn hẳn Ong rừng (`210 HP`, `3 DEF`).
* Đốt áp sát mạnh gây sát thương cao và đẩy lùi mạnh (`ENM-ELITE-BEE-STING`).
* Phóng cầu độc vòng cung tầm xa (`ENM-ELITE-BEE-SPIT`) để lại vũng độc ngắn dưới đất — giúp người chơi làm quen cơ chế né độc trước khi đối đầu Ong Chúa.

### **Lợn cây**

Vai trò: Sinh vật trung lập, thiên về cận chiến.

Hành vi và kỹ năng:

* Không chủ động tấn công; chỉ trở nên thù địch khi bị người chơi tấn công.  
* Dùng cú húc mạnh để gây sát thương và đẩy lùi mục tiêu.  
* Sau khi lấy đà, lao thẳng theo một hướng; người chơi có thể né sang bên để tránh đòn.

### **Sói rừng**

Vai trò: Áp sát, truy đuổi.

Hành vi và kỹ năng:

* Chủ động tấn công khi phát hiện người chơi trong phạm vi nhất định.  
* Di chuyển nhanh, cắn liên tiếp và có thể lùi ra xa trước khi lao vào lần nữa.  
* Có thể phối hợp theo cặp hoặc nhóm nhỏ để tiếp cận người chơi từ nhiều hướng.

### **Dây leo ký sinh**

Vai trò: Phục kích, khống chế.

Hành vi và kỹ năng:

* Ngụy trang giữa cây cỏ và chỉ tấn công khi người chơi bước vào phạm vi.  
* Vươn dây leo quất vào mục tiêu hoặc quấn chân để làm chậm người chơi trong thời gian ngắn.  
* Có phạm vi di chuyển hạn chế nhưng nguy hiểm khi kết hợp với enemy khác.

## **3.2. Mini-boss**

### **Ong chúa**

Vai trò: Mini-boss, kết hợp tấn công tầm xa và triệu hồi.

Mô tả: Ong chúa là thủ lĩnh của đàn ong trong Mộc Thành, bảo vệ tổ và phản ứng dữ dội trước những kẻ xâm nhập.

Kỹ năng và hành vi:

* Lao nhanh về phía người chơi để gây sát thương, sau đó bay lùi ra xa.  
* Phóng độc từ xa, tạo vùng nguy hiểm tồn tại trong thời gian ngắn.  
* Triệu hồi ong rừng hỗ trợ khi trận chiến kéo dài hoặc khi máu giảm xuống dưới một ngưỡng nhất định.  
* Ở giai đoạn cuối, tăng tần suất tấn công và kết hợp lao tới với phóng độc.

Thử thách chính: Người chơi phải né đòn của Ong chúa đồng thời xử lý ong rừng được triệu hồi.

## **3.3. Boss**

### **Mộc Hươu**

Vai trò: Boss chính, cận chiến và khống chế khu vực.

Mô tả: Mộc Hươu là thần thú bảo hộ khu rừng Mộc Thành. Việc khai thác nguồn năng lượng dưới lòng đất đã phá vỡ cân bằng tự nhiên và khiến Mộc Hươu dần bị tha hóa. Nó mất khả năng phân biệt kẻ phá hoại với những sinh vật vô tội, trở thành mối đe dọa đối với toàn bộ khu vực.

Kỹ năng và hành vi:

* Húc bằng sừng: Lấy đà rồi lao thẳng về phía người chơi, gây sát thương lớn nếu trúng đòn.  
* Rễ cây trỗi dậy: Triệu hồi rễ cây từ mặt đất để tấn công hoặc hạn chế khu vực di chuyển.  
* Xung kích tha hóa: Phát ra một đợt năng lượng quanh cơ thể, gây sát thương trong phạm vi gần.  
* Cuồng nộ: Khi máu giảm thấp, tăng tốc độ tấn công và kết hợp các kỹ năng liên tiếp.

Các giai đoạn chiến đấu:

* Giai đoạn 1: Dùng đòn húc và tấn công cận chiến cơ bản để người chơi làm quen với nhịp đánh.  
* Giai đoạn 2: Kết hợp rễ cây và xung kích tha hóa, khiến đấu trường nguy hiểm hơn.  
* Giai đoạn 3: Khi máu thấp, Mộc Hươu tấn công dồn dập, đòi hỏi người chơi canh thời điểm né đòn chính xác.

Thử thách chính: Người chơi phải đọc dấu hiệu trước mỗi đòn đánh, quản lý không gian an toàn và tránh bị rễ cây khống chế khi Mộc Hươu lao tới.

# **4\. Bảng tổng hợp enemy Mộc Thành**

| Tên enemy | Phân loại | Vai trò chính |
| :---- | :---- | :---- |
| Ong rừng | Enemy thường | Áp sát, tấn công theo đàn |
| Ong Tinh Anh | Enemy tinh anh (Elite) | Cận vệ hang ong, đốt mạnh & phóng độc tầm xa |
| Lợn cây | Enemy thường | Trung lập, cận chiến mạnh |
| Sói rừng | Enemy thường | Truy đuổi, phối hợp nhóm |
| Dây leo ký sinh | Enemy thường | Phục kích, khống chế |
| Ong chúa | Mini-boss | Tấn công tầm xa, triệu hồi ong rừng |
| Mộc Hươu | Boss | Cận chiến, khống chế đấu trường |

