**THIẾT KẾ HỆ THỐNG TRANG BỊ**

**ARTIFACT EQUIPMENT SYSTEM**

*Bản đề xuất thiết kế – Version 1.0*

# **1\. Tổng quan**

Artifact là hệ thống trang bị giúp người chơi tùy chỉnh sức mạnh và định hướng xây dựng nhân vật. Người chơi có 6 ô Artifact. Mỗi món cung cấp các dòng chỉ số (Stat Lines); độ hiếm càng cao thì số dòng chỉ số càng nhiều.

Mục tiêu thiết kế:

* Tạo động lực khám phá, săn tìm và thay thế trang bị trong suốt quá trình chơi.  
* Cho phép người chơi xây dựng nhiều hướng nhân vật thay vì chỉ tăng một chỉ số sức mạnh.  
* Độ hiếm thể hiện tiềm năng tùy biến, nhưng không khiến trang bị cấp thấp trở nên vô dụng ngay lập tức.  
* Hệ thống dễ mở rộng khi bổ sung khu vực, quái vật, Boss và nội dung cuối game.

# **2\. Sáu ô trang bị Artifact**

Đề xuất sáu vị trí trang bị. Tên gọi có thể đổi theo phong cách thế giới game; vai trò cơ học của từng ô nên được giữ rõ ràng.

| Ô trang bị | Vai trò đề xuất | Nhóm chỉ số phù hợp |
| :---- | :---- | :---- |
| 1\. Mũ / Head | Sinh tồn hoặc nhận thức chiến đấu | HP, Phòng thủ, Kháng hiệu ứng, Tỉ lệ chí mạng |
| 2\. Giáp / Chest | Nguồn chỉ số phòng thủ chính | HP, Phòng thủ, Giảm sát thương, Kháng nguyên tố |
| 3\. Găng / Gloves | Sức tấn công và tốc độ ra đòn | ATK, Tốc độ đánh, Tỉ lệ chí mạng, Sát thương kỹ năng |
| 4\. Giày / Boots | Di chuyển và né tránh | Tốc độ di chuyển, Thể lực, Né tránh, Giảm hồi chiêu |
| 5\. Nhẫn / Ring | Ô tùy biến thiên về chỉ số phụ | ATK, HP, Chí mạng, Hồi phục, Kháng nguyên tố |
| 6\. Dây chuyền / Amulet | Định hướng lối chơi hoặc sức mạnh đặc thù | Sát thương nguyên tố, Hiệu quả kỹ năng, Hồi năng lượng, Kháng hiệu ứng |

Lưu ý: Đây là phân vai đề xuất, không phải giới hạn cứng. Có thể cho phép nhiều ô cùng xuất hiện một số chỉ số, nhưng nên quy định một vài chỉ số đặc trưng để mỗi vị trí có bản sắc riêng.

# **3\. Bậc hiếm và số dòng chỉ số**

Mỗi Artifact có một bậc hiếm. Bậc hiếm quyết định số dòng chỉ số ban đầu mà món đồ sở hữu. Một dòng chỉ số là một thuộc tính cộng thêm cho nhân vật, ví dụ \+HP, \+ATK hoặc \+Tỉ lệ chí mạng.

| Độ hiếm | Số dòng | Định vị | Mục đích sử dụng |
| :---- | :---- | :---- | :---- |
| Common | 1 | Cơ bản | Trang bị khởi đầu, dễ kiếm. |
| Rare | 2 | Phát triển | Bắt đầu tạo lựa chọn kết hợp chỉ số. |
| Epic | 3 | Chuyên hóa | Hỗ trợ rõ rệt một hướng xây dựng nhân vật. |
| Legendary | 4 | Cao cấp | Tiềm năng tùy biến cao, là mục tiêu săn tìm dài hạn. |

Quy tắc cốt lõi:

* Common luôn có 1 dòng chỉ số.  
* Rare luôn có 2 dòng chỉ số.  
* Epic luôn có 3 dòng chỉ số.  
* Legendary luôn có 4 dòng chỉ số.  
* Số dòng được xác định khi tạo vật phẩm. Nâng cấp cấp độ món đồ không tự động thêm dòng.  
* Các dòng được chọn từ nhóm chỉ số hợp lệ của ô trang bị và có giá trị nằm trong một khoảng nhất định.

# **4\. Cấu trúc chỉ số của Artifact**

## **4.1. Dòng chỉ số (Stat Line)**

Mỗi dòng chỉ số gồm tên thuộc tính, giá trị cộng thêm và đơn vị hiển thị. Ví dụ: ATK \+8; HP \+120; Tỉ lệ chí mạng \+2.5%; Kháng Hỏa \+4%.

| Nhóm | Ví dụ thuộc tính | Vai trò |
| :---- | :---- | :---- |
| Tấn công | ATK, Sát thương vật lý, Sát thương nguyên tố | Tăng khả năng gây sát thương. |
| Phòng thủ | HP, Phòng thủ, Giảm sát thương | Tăng khả năng sống sót. |
| Chiến đấu | Tỉ lệ chí mạng, Sát thương chí mạng, Tốc độ đánh | Tác động đến hiệu quả giao tranh. |
| Kỹ năng | Giảm hồi chiêu, Hiệu quả kỹ năng, Hồi năng lượng | Hỗ trợ tần suất và sức mạnh kỹ năng. |
| Tiện ích | Tốc độ di chuyển, Thể lực, Kháng hiệu ứng | Tăng cơ động và khả năng thích ứng. |

## **4.2. Chỉ số cố định và chỉ số ngẫu nhiên**

Đề xuất sử dụng cơ chế chỉ số ngẫu nhiên có giới hạn: mỗi ô trang bị có một nhóm chỉ số được phép xuất hiện. Khi vật phẩm rơi ra, hệ thống chọn số dòng theo độ hiếm, sau đó chọn thuộc tính và giá trị trong khoảng cho phép.

* Không cho một Artifact xuất hiện hai dòng trùng cùng một thuộc tính, trừ khi có thiết kế đặc biệt cho phép.  
* Mỗi dòng có giá trị tối thiểu – tối đa. Vật phẩm cùng độ hiếm vẫn có thể khác nhau về chất lượng.  
* Thuộc tính có ảnh hưởng lớn như Tỉ lệ chí mạng hoặc Sát thương chí mạng nên có trọng số xuất hiện thấp hơn.  
* Các thuộc tính phần trăm cần được kiểm soát cộng dồn để tránh một chỉ số bị khai thác quá mức.

# **5\. Giá trị chỉ số theo độ hiếm**

Độ hiếm quyết định số dòng. Để Legendary không vượt trội tuyệt đối chỉ nhờ có nhiều dòng, nên tách biệt số dòng và giá trị từng dòng.

| Yếu tố | Quy tắc đề xuất |
| :---- | :---- |
| Số dòng | Cố định theo bậc hiếm: 1 / 2 / 3 / 4\. |
| Giá trị mỗi dòng | Lấy trong khoảng theo cấp độ vật phẩm; có thể dùng cùng một khoảng giữa các độ hiếm để số dòng là lợi thế chính. |
| Chất lượng dòng | Có thể chia thấp / trung bình / cao trong khoảng giá trị; không nhất thiết hiển thị thêm cấp chất lượng. |
| Độ hiếm | Không nên đồng thời tăng mạnh cả số dòng lẫn giá trị từng dòng nếu chưa kiểm thử cân bằng. |

Khuyến nghị phiên bản đầu: để độ hiếm chỉ quyết định số dòng; giá trị của mỗi dòng chủ yếu phụ thuộc cấp độ vật phẩm. Cách này dễ kiểm soát sức mạnh. Sau khi kiểm thử, có thể điều chỉnh biên giá trị của Legendary nếu cần.

# **6\. Cấp độ vật phẩm và tiến trình nâng cấp**

Đề xuất phân biệt cấp độ nhân vật, cấp độ vật phẩm và độ hiếm. Độ hiếm quyết định số dòng; cấp độ vật phẩm quyết định mức giá trị nền của các dòng. Như vậy một món Common cấp cao vẫn có thể hữu ích hơn món Legendary cấp thấp trong một số tình huống.

| Thành phần | Ảnh hưởng |
| :---- | :---- |
| Cấp độ vật phẩm | Quyết định mức nền hoặc khoảng giá trị của chỉ số. |
| Độ hiếm | Quyết định số dòng chỉ số. |
| Nâng cấp vật phẩm | Tăng giá trị các dòng hiện có theo từng mốc nâng cấp. |
| Thay đổi dòng | Chưa đưa vào phiên bản cơ bản; có thể là tính năng mở rộng. |

## **6.1. Nâng cấp đề xuất**

* Người chơi dùng tiền tệ và nguyên liệu để tăng cấp Artifact.  
* Mỗi cấp nâng cấp tăng nhẹ giá trị các dòng đang có.  
* Nâng cấp không tự thêm dòng mới và không thay đổi độ hiếm.  
* Có thể đặt giới hạn nâng cấp theo tiến trình khu vực hoặc cấp độ nhân vật.  
* Chi phí tăng dần để người chơi cân nhắc món đồ nào đáng đầu tư.

# **7\. Bộ Artifact và hiệu ứng kết hợp**

Đây là tính năng mở rộng được khuyến nghị, không bắt buộc triển khai ngay. Một số Artifact có thể thuộc cùng một bộ (Set); trang bị nhiều món cùng bộ sẽ kích hoạt hiệu ứng cộng thêm.

| Mốc bộ | Hiệu ứng đề xuất |
| :---- | :---- |
| 2 món cùng bộ | Hiệu ứng nhỏ, hỗ trợ một hướng chơi. |
| 4 món cùng bộ | Hiệu ứng mạnh hơn, tạo bản sắc cho bộ trang bị. |
| 6 món cùng bộ | Có thể dành cho nội dung cao cấp nếu muốn cả sáu ô tham gia Set Bonus. |

Ví dụ định hướng: Bộ Thợ Săn tăng sát thương lên quái vật; Bộ Hộ Vệ tăng khả năng chống chịu; Bộ Nguyên Tố tăng hiệu quả sát thương nguyên tố. Con số cụ thể cần cân bằng sau khi xác định công thức chiến đấu.

# **8\. Nguồn nhận Artifact**

Artifact có thể nhận được thông qua mở rương, đánh bại Boss và hoàn thành một số nhiệm vụ. Mỗi nguồn có phạm vi độ hiếm riêng, giúp phần thưởng tương xứng với mức độ khám phá và thử thách.

## **8.1. Rương**

Khi mở rương, hệ thống chọn ngẫu nhiên một Artifact trong khoảng độ hiếm tương ứng. Tỷ lệ xuất hiện cụ thể của từng bậc hiếm sẽ được cân bằng ở giai đoạn sau.

| Loại rương | Độ hiếm | Cơ chế phần thưởng |
| :---- | :---- | :---- |
| Rương thường | Common – Rare | Ngẫu nhiên một Artifact Common hoặc Rare. |
| Rương cao cấp | Rare – Epic | Ngẫu nhiên một Artifact Rare hoặc Epic. |
| Rương ẩn | Epic – Legendary | Ngẫu nhiên một Artifact Epic hoặc Legendary. |

## **8.2. Phần thưởng từ Boss**

* Mini-Boss: khi bị đánh bại, Mini-Boss rơi ra Artifact Epic.  
* Boss cuối: khi bị đánh bại, Boss cuối rơi ra Artifact Legendary.

Đây là nguồn nhận trang bị độ hiếm cao gắn với thử thách chiến đấu. Nếu Boss có thể bị đánh bại nhiều lần, cần xác định riêng cơ chế nhận thưởng lặp lại và giới hạn phần thưởng để tránh mất cân bằng.

## **8.3. Phần thưởng nhiệm vụ**

Một số nhiệm vụ có thể trao Artifact trực tiếp. Độ hiếm phần thưởng được xác định dựa trên độ khó, thời lượng, số bước thực hiện và tầm quan trọng của nhiệm vụ.

* Nhiệm vụ đơn giản: có thể trao Artifact Common.  
* Nhiệm vụ có độ khó trung bình: có thể trao Artifact Rare.  
* Nhiệm vụ khó hoặc yêu cầu nhiều bước: có thể trao Artifact Epic.  
* Nhiệm vụ đặc biệt, nhiệm vụ cốt truyện quan trọng hoặc chuỗi nhiệm vụ có thử thách lớn: có thể trao Artifact Legendary.

Không phải nhiệm vụ nào cũng bắt buộc trao Artifact. Với nhiệm vụ có phần thưởng trang bị, nên xác định trước độ hiếm hoặc nhóm phần thưởng để người chơi hiểu giá trị của nhiệm vụ. Chỉ dùng phần thưởng ngẫu nhiên khi đó là chủ đích thiết kế.

## **8.4. Nguyên tắc phân phối phần thưởng**

* Rương trao phần thưởng ngẫu nhiên trong khoảng độ hiếm đã quy định.  
* Mini-Boss và Boss cuối là các mốc phần thưởng chiến đấu có độ hiếm cao.  
* Nhiệm vụ trao phần thưởng theo mức độ thử thách và tầm quan trọng.  
* Tỷ lệ cụ thể giữa các độ hiếm trong từng loại rương cần được thiết lập sau khi xác định tốc độ tiến trình và số lượng rương trong game.  
* Cần tránh để người chơi farm vô hạn Epic hoặc Legendary mà không có giới hạn hay chi phí tương xứng.

# **9\. Giao diện và thông tin hiển thị**

* Hiển thị đủ 6 ô Artifact trên màn hình trang bị nhân vật.  
* Mỗi ô thể hiện biểu tượng, tên, độ hiếm và cấp độ vật phẩm.  
* Khi chọn Artifact, hiển thị toàn bộ dòng chỉ số và giá trị cộng thêm.  
* Khi so sánh với món đang trang bị, làm nổi bật chỉ số tăng và giảm; không chỉ hiển thị một con số sức mạnh tổng hợp.  
* Màu sắc gợi ý: Common – xám/trắng; Rare – xanh lam; Epic – tím; Legendary – vàng/cam.  
* Cho phép khóa vật phẩm để tránh bán hoặc phân rã nhầm.

# **10\. Ví dụ minh họa Artifact**

| Độ hiếm | Tên ví dụ | Các dòng chỉ số minh họa |
| :---- | :---- | :---- |
| Common | Mũ Da Cũ | HP \+80 |
| Rare | Mũ Gác Rừng | HP \+110; Phòng thủ \+6 |
| Epic | Mũ Hiệp Sĩ Rừng | HP \+140; Phòng thủ \+8; Kháng Mộc \+4% |
| Legendary | Vương Miện Cổ Thụ | HP \+170; Phòng thủ \+10; Kháng Mộc \+6%; Giảm hồi chiêu \+3% |

Các con số chỉ nhằm minh họa cấu trúc 1–4 dòng, chưa phải chỉ số cân bằng chính thức. Giá trị thực tế cần phụ thuộc cấp độ vật phẩm, công thức sát thương và nhịp độ tiến trình.

# **11\. Quy tắc cân bằng và chống lỗi hệ thống**

* Không để một chỉ số đơn lẻ vượt trội đến mức mọi cách xây dựng nhân vật đều phải ưu tiên nó.  
* Đặt giới hạn hợp lý cho chỉ số phần trăm cộng dồn, đặc biệt là chí mạng, giảm hồi chiêu, tốc độ đánh và giảm sát thương.  
* Không để các dòng trên cùng Artifact tạo ra tổ hợp vô dụng hoặc mâu thuẫn với vai trò ô trang bị.  
* Tỷ lệ rơi Legendary cần được kiểm thử theo thời lượng chơi dự kiến.  
* Bảo đảm người chơi có thể hoàn thành nội dung chính bằng trang bị Rare/Epic phù hợp.  
* Có cơ chế xử lý trang bị thừa như bán, phân rã hoặc đổi lấy nguyên liệu.

# **12\. Các quyết định cần chốt ở giai đoạn tiếp theo**

| Hạng mục | Đề xuất mặc định | Trạng thái |
| :---- | :---- | :---- |
| Tên chính thức của 6 ô | Mũ, Giáp, Găng, Giày, Nhẫn, Dây chuyền | Cần xác nhận |
| Số dòng theo độ hiếm | Common 1, Rare 2, Epic 3, Legendary 4 | Đã chốt theo yêu cầu |
| Chỉ số cố định hay ngẫu nhiên | Ngẫu nhiên trong nhóm chỉ số hợp lệ của từng ô | Đề xuất |
| Cấp độ vật phẩm | Ảnh hưởng giá trị chỉ số, tách biệt độ hiếm | Đề xuất |
| Nâng cấp | Tăng giá trị dòng hiện có, không thêm dòng | Đề xuất |
| Set Bonus | Mốc 2/4 món, có thể mở rộng lên 6 món | Tùy chọn |
| Nguồn rơi và tỷ lệ | Phân bổ theo quái, Boss, nhiệm vụ và khu vực | Cần cân bằng |
| Đổi dòng / Reroll | Chưa triển khai trong phiên bản đầu | Để sau |

# **13\. Tóm tắt hệ thống**

Người chơi có 6 ô Artifact. Mỗi Artifact thuộc một trong bốn bậc hiếm và sở hữu số dòng chỉ số tương ứng: Common \= 1, Rare \= 2, Epic \= 3, Legendary \= 4\. Các dòng được chọn từ nhóm thuộc tính hợp lệ của từng ô. Độ hiếm quyết định số dòng, cấp độ vật phẩm quyết định giá trị chỉ số, còn nâng cấp làm tăng giá trị các dòng đang có. Hệ thống có thể mở rộng bằng Set Bonus, thay đổi dòng và các nguồn trang bị đặc biệt ở giai đoạn sau.