**QUEST DESIGN**

**THE WITCH FADE**

*Tài liệu thiết kế nhiệm vụ theo khu vực*

 

# **1\. Tổng quan**

Tài liệu mô tả đầy đủ cấu trúc nhiệm vụ, điều kiện mở khóa, luồng di chuyển, phần thưởng và ghi chú triển khai cho tuyến nhiệm vụ khu vực nguyên tố Mộc.

Phạm vi tài liệu hiện tại chỉ bao gồm tuyến nhiệm vụ khu vực Mộc: Làng Tân Thủ, Làng Giao Thương, các tuyến đường liên quan, Khu vực 1, Mộc Thành và Khu rừng 2\. Các khu vực nguyên tố khác sẽ được thiết kế sau.

# **2\. Quy ước**

· Node: Điểm nhiệm vụ hoặc địa điểm/nhóm nội dung trong luồng nhiệm vụ.

· Quest chính: Nhiệm vụ bắt buộc để tiến triển cốt truyện và nhận Mảnh chìa khóa Mộc.

· Điều kiện mở khóa: Hành động hoặc nhiệm vụ phải hoàn thành trước khi tiếp tục.

· Flag: Trạng thái hệ thống dùng để ghi nhận tiến độ nhiệm vụ.

# **3\. Quest Flow – Mộc Thành**

Người chơi bắt đầu tại Làng Tân Thủ, di chuyển qua Làng Giao Thương và Mộc Thành, sau đó tiến vào Khu rừng 2 để điều tra và đối đầu với Mộc Hươu.

| Luồng | Nội dung | Kết quả |
| :---- | :---- | :---- |
| 1 → 2 | Đánh bại bầy Ong rừng, giải cứu chủ thương | Mở đường đến Làng Giao Thương; nhận cảnh báo về đàn Ong đang bao vây làng. |
| 2 → 3 | Dọn bầy Ong trước cổng làng | Vào được Làng Giao Thương và gặp Trưởng làng. |
| 3 | Điều tra nguyên nhân bầy Ong tấn công (MQ-MOC-01A) | Thu thập manh mối về nơi làm tổ và nguồn thức ăn bị xáo trộn. |
| 3 | Chuẩn bị đẩy lùi bầy Ong (MQ-MOC-01B) | Thu thập nguyên liệu, nhận vật dụng hỗ trợ trước khi đến tổ Ong. |
| 3 → 4, M | Tiến đến tổ và đánh bại Ong chúa | Hoàn thành mini-boss; node M cần xác định cụ thể. |
| 4 → 3 | Quay về Làng Giao Thương báo cáo | Nhận thư giới thiệu từ Trưởng làng. |
| 3 → 5 | Đến Mộc Thành, gặp Chủ thành | Mở tuyến nhiệm vụ Mộc Hươu và quyền vào Khu rừng 2\. |
| 5 → 6 | Thực hiện các nhiệm vụ điều tra và chuẩn bị nghi lễ | Mở các nhiệm vụ truy tìm dấu vết, thu thập nguyên liệu và dựng tế đàn. |
| 6 → 7, 8 | Hoàn thành các điều kiện triệu hiện | Mộc Hươu xuất hiện tại đấu trường Boss và mở trận chiến. |
| 6, 7, 8 → 5 | Quay lại Mộc Thành báo cáo | Nhận Mảnh chìa khóa Mộc. |

# **4\. Chi tiết nhiệm vụ – Mộc Thành**

## **4.1. SQ-MOC-01 – Giải cứu thương đội**

**Mục đích:** Giới thiệu mối đe dọa từ Ong rừng và tạo lý do để người chơi tiến đến Làng Giao Thương.

**Điểm bắt đầu:** Tuyến đường từ Làng Tân Thủ đến Làng Giao Thương.

NPC trả nhiệm vụ: Chủ thương.

NPC nhận nhiệm vụ: Không có NPC giao nhiệm vụ; sự kiện phục kích diễn ra trên tuyến đường khi người chơi di chuyển từ Làng Tân Thủ đến Làng Giao Thương.

Điều kiện mở khóa: Sự kiện phục kích được kích hoạt khi người chơi di chuyển trên tuyến đường đến Làng Giao Thương.

Mục tiêu:

· Phát hiện Ong rừng xuất hiện dọc đường; mật độ tăng dần khi đến gần làng.

· Phát hiện một thương đội nhỏ đang bị Ong rừng tấn công.

· Đánh bại toàn bộ Ong rừng đang tấn công thương đội.

· Nói chuyện với chủ thương để nhận thông tin về tình trạng làng.

**Điều kiện hoàn thành:** Đợt Ong phục kích bị đánh bại và người chơi đã nói chuyện với chủ thương.

**Phần thưởng / mở khóa:** Mở đường đến Làng Giao Thương; nhận cảnh báo về đàn Ong bao vây làng.

Điểm kế tiếp: Làng Giao Thương (3).

**Ghi chú thiết kế:** Chủ thương cảm ơn người chơi và cảnh báo rằng lối vào Làng Giao Thương đang bị Ong rừng phong tỏa.

## **4.2. MQ-MOC-01 – Giải vây Làng Giao Thương**

**Mục đích:** Cho người chơi tiếp cận làng, tìm hiểu khủng hoảng và mở nhiệm vụ Ong chúa.

**Điểm bắt đầu:** Cổng Làng Giao Thương (3)

**NPC nhận nhiệm vụ:** Trưởng làng

**NPC trả nhiệm vụ:** Trưởng làng

**Điều kiện mở khóa**

Mục tiêu:

· Đánh bại bầy Ong rừng đang bao vây lối ra vào làng (3).

· Nói chuyện với trưởng làng.

· Tìm hiểu tình trạng khô cằn và các cuộc tấn công của Ong rừng.

· Nhận lời đề nghị giúp làng xử lý vấn nạn Ong để đổi lấy thư giới thiệu đến gặp chủ thành.

**Điều kiện hoàn thành:** Bầy Ong trước cổng bị đánh bại và trưởng làng giao nhiệm vụ tiêu diệt Ong chúa.

**Điểm kế tiếp:** khu rừng 1, Mini-boss (4, M)

**Phần thưởng / mở khóa:** Mở quyền vào làng và nhận nhiệm vụ Ong chúa.

**Ghi chú thiết kế:** Trưởng làng sợ nhà vua và Tòa Dị Giáo nên ấp úng, né tránh khi người chơi hỏi nguyên nhân thật sự.

## **4.2A. MQ-MOC-01A – Điều tra nguyên nhân bầy Ong tấn công**

**Mục đích:** Giúp người chơi tìm hiểu nguyên nhân khiến bầy Ong rừng liên tục tấn công thương đội và dân cư Làng Giao Thương, thay vì chỉ tiêu diệt chúng.

**Điểm bắt đầu:** Làng Giao Thương, sau khi người chơi đã giúp dọn bầy Ong tại cổng làng.

**NPC nhận nhiệm vụ:** Trưởng làng Làng Giao Thương.

**NPC trả nhiệm vụ:** Trưởng làng Làng Giao Thương.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-01 – Giải vây Làng Giao Thương.

**Mục tiêu:** 1\. Hỏi chuyện người dân và thương nhân về những lần Ong rừng xuất hiện.  
2\. Kiểm tra dấu vết tại tuyến đường vận chuyển gần làng.  
3\. Tìm một số tổ Ong nhỏ bị bỏ lại và các dấu hiệu cho thấy nơi sinh sống của chúng đã bị xáo trộn.  
4\. Đến khu vực gần tổ Ong chúa để phát hiện đàn Ong tập trung quanh một nguồn thức ăn/năng lượng.  
5\. Quay lại báo cáo với Trưởng làng.

**Điều kiện hoàn thành:** Người chơi thu thập đủ manh mối và báo cáo kết quả cho Trưởng làng.

**Phần thưởng / mở khóa:** Mở nhiệm vụ chuẩn bị đẩy lùi bầy Ong; người chơi biết rằng cần xử lý nguồn tập trung của đàn Ong thay vì chỉ đối phó với những cá thể xuất hiện quanh làng.

**Ghi chú thiết kế:** Nguyên nhân đề xuất: khu vực làm tổ và nguồn thức ăn của đàn Ong bị xáo trộn bởi hoạt động khai thác/mở đường gần rừng, khiến chúng trở nên hung hãn và tràn xuống tuyến đường dân cư. Đây là nguyên nhân cục bộ của bầy Ong, không khẳng định có liên hệ trực tiếp với Mộc Hươu hay Ilvaran nếu cốt truyện chưa xác nhận.

## **4.2B. MQ-MOC-01B – Chuẩn bị đẩy lùi bầy Ong**

**Mục đích:** Chuẩn bị vật dụng và hỗ trợ cần thiết trước khi người chơi tiến đến khu vực tổ Ong chúa, giúp cuộc đối đầu có sự chuẩn bị và kéo dài tuyến nhiệm vụ.

**Điểm bắt đầu:** Làng Giao Thương.

**NPC nhận nhiệm vụ:** Trưởng làng Làng Giao Thương.

**NPC trả nhiệm vụ:** Trưởng làng Làng Giao Thương.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-01A – Điều tra nguyên nhân bầy Ong tấn công.

**Mục tiêu:** 1\. Thu thập 3 bó thảo dược có mùi mạnh tại khu vực ven đường.  
2\. Đánh bại các quái vật nhỏ quanh tuyến đường để thu thập 4 lớp sáp cứng dùng gia cố trang bị bảo hộ.  
3\. Mang nguyên liệu đến gặp thợ thủ công trong làng để chuẩn bị các vật dụng hỗ trợ theo bối cảnh game.  
4\. Nhận vật phẩm nhiệm vụ và quay lại báo cáo với Trưởng làng.

**Điều kiện hoàn thành:** Người chơi giao đủ nguyên liệu, nhận vật dụng chuẩn bị và báo cáo lại với Trưởng làng.

**Phần thưởng / mở khóa:** Nhận bộ vật dụng hỗ trợ nhiệm vụ (ví dụ: vật phẩm xua Ong dùng trong gameplay) và mở bước tiến đến khu vực tổ Ong chúa.

**Ghi chú thiết kế:** Các nguyên liệu và vật dụng là yếu tố giả tưởng trong game. Có thể thể hiện hiệu quả bằng cách giảm số Ong nhỏ xuất hiện trên đường đến tổ hoặc mở một lối tiếp cận an toàn hơn; không nên khiến trận Ong chúa mất đi tính thử thách.

Điều chỉnh luồng nhiệm vụ Ong:  
\+ MQ-MOC-01 – Giải vây Làng Giao Thương: dọn bầy Ong tại cổng để người chơi vào làng.  
\+ MQ-MOC-01A – Điều tra nguyên nhân: thu thập lời kể và dấu vết để xác định nơi làm tổ/nguồn thức ăn bị xáo trộn.  
\+ MQ-MOC-01B – Chuẩn bị đẩy lùi bầy Ong: thu thập nguyên liệu và nhận vật dụng hỗ trợ.  
\+ MQ-MOC-02 – Tiêu diệt Ong chúa: tiến đến tổ và xử lý nguồn tập trung của đàn Ong.  
Hai nhiệm vụ MQ-MOC-01A và MQ-MOC-01B làm chậm nhịp tiến triển hợp lý, đồng thời bổ sung khám phá, thu thập và chiến đấu trước mini-boss.

## **4.3. MQ-MOC-02 – Tiêu diệt Ong chúa**

**Mục đích:** Loại bỏ nguồn chỉ huy đàn Ong rừng đang đe dọa Làng Giao Thương.

**Điểm bắt đầu:** Nhận tại Làng Giao Thương; mục tiêu ở Khu vực 1\.

NPC trả nhiệm vụ: Trưởng làng.

NPC nhận nhiệm vụ: Trưởng làng.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-01.

Mục tiêu:

· Tiến vào Khu vực 1\.

· Tìm khu vực tổ của Ong rừng.

· Đối đầu và đánh bại Ong chúa.

· Quay lại Làng Giao Thương để báo cáo.

**Điều kiện hoàn thành:** Ong chúa bị đánh bại; người chơi có thể quay về trưởng làng.

**Phần thưởng / mở khóa:** Nhận thư giới thiệu để được gặp chủ thành Mộc Thành.

Điểm kế tiếp: Mộc Thành (5), sau khi nhận thư giới thiệu từ Trưởng làng.

**Ghi chú thiết kế:** Ong chúa là mini-boss. Đánh bại nó giúp giải quyết mối đe dọa trực tiếp từ đàn Ong.

## **4.4. MQ-MOC-03 – Xin phép vào Khu rừng 2**

**Mục đích:** Đưa người chơi đến Mộc Thành và thiết lập mục tiêu chính của khu vực.

**Điểm bắt đầu:** Cổng Mộc Thành, sau khi nhận thư giới thiệu.

NPC trả nhiệm vụ: Chủ thành.

NPC nhận nhiệm vụ: Lính canh tại cổng Mộc Thành (tiếp nhận thư giới thiệu và hướng dẫn thủ tục vào thành).

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-02, có thư giới thiệu.

Mục tiêu:

· Đưa thư giới thiệu cho lính canh.

· Chờ lính canh xác nhận và cho phép vào thành.

· Gặp chủ thành tại tòa thành chính.

· Xin phép vào khu rừng bị phong tỏa.

· Chấp nhận nhiệm vụ giải quyết vấn đề liên quan đến Mộc Hươu.

**Điều kiện hoàn thành:** Chủ thành cho phép người chơi vào Khu rừng 2 và giao nhiệm vụ.

**Phần thưởng / mở khóa:** Mở quyền vào Khu rừng 2 và hai nhiệm vụ điều tra/chuẩn bị nghi lễ.

Điểm kế tiếp: Khu rừng 2 (6), sau khi Chủ thành giao hai nhiệm vụ điều tra và chuẩn bị nghi lễ.

**Ghi chú thiết kế:** Khi ở riêng với người chơi, chủ thành nói rõ lệnh chặt phá rừng vô tội vạ của Ilvaran đã phá hủy môi trường sống và xâm phạm vùng đất linh thiêng, khiến Mộc Hươu nổi giận.

## **4.5. MQ-MOC-04A – Truy tìm dấu vết Mộc Hươu**

**Mục đích:** Xác định nơi Mộc Hươu xuất hiện bằng cách lần theo dấu vết trong Khu rừng 2\.

**Điểm bắt đầu:** Khu rừng 2\.

NPC trả nhiệm vụ: Không cần NPC trả nhiệm vụ; hoàn thành trực tiếp tại Khu rừng 2 khi thu thập đủ ba dấu vết.

NPC nhận nhiệm vụ: Chủ thành.

**Điều kiện mở khóa:** Chủ thành giao nhiệm vụ sau cuộc gặp tại Mộc Thành.

Mục tiêu:

· Tìm dấu chân lớn in sâu dưới mặt đất.

· Tìm các vết cào trên thân cây.

· Tìm dấu vết năng lượng nguyên tố Mộc còn sót lại.

· Tập hợp đủ ba dấu vết để xác định địa điểm Mộc Hươu thường xuất hiện.

**Điều kiện hoàn thành:** Thu thập đủ 3/3 dấu vết.

**Phần thưởng / mở khóa:** Hoàn thành điều kiện thứ nhất để Mộc Hươu xuất hiện.

Điểm kế tiếp: Khu vực tế đàn trong Khu rừng 2 (6). Chờ MQ-MOC-04B hoàn thành để kích hoạt bước triệu hiện.

## **4.6. MQ-MOC-04B – Dựng tế đàn**

**Mục đích:** Khôi phục nghi lễ cổ xưa mà người dân từng sử dụng để giao tiếp với Mộc Hươu.

**Điểm bắt đầu:** Nhận tại Mộc Thành; thực hiện ở Mộc Thành và Khu rừng 2\.

NPC trả nhiệm vụ: Không cần NPC trả nhiệm vụ; hoàn thành trực tiếp tại tế đàn trong Khu rừng 2\.

NPC nhận nhiệm vụ: Chủ thành.

**Điều kiện mở khóa:** Chủ thành giao nhiệm vụ sau cuộc gặp tại Mộc Thành.

Mục tiêu:

· Đến Mộc Thành mua/thu thập đủ vật phẩm tế lễ.

· Tiến vào Khu rừng 2\.

· Tìm địa điểm người dân trước đây từng dùng để làm lễ tế Mộc Hươu.

· Đặt vật phẩm tế lễ vào đúng vị trí và kích hoạt tế đàn.

**Điều kiện hoàn thành:** Tế đàn được dựng hoàn chỉnh và kích hoạt.

**Phần thưởng / mở khóa:** Hoàn thành điều kiện thứ hai để Mộc Hươu xuất hiện.

Điểm kế tiếp: Khu vực tế đàn trong Khu rừng 2 (6). Chờ MQ-MOC-04A hoàn thành để kích hoạt bước triệu hiện.

**Ghi chú thiết kế:** Cần chốt danh sách vật phẩm, số lượng, giá mua và NPC/cửa hàng bán.

## **4.7. MQ-MOC-05 – Triệu hiện Mộc Hươu**

**Mục đích:** Kết hợp kết quả điều tra và nghi lễ để khiến Mộc Hươu xuất hiện tại đấu trường Boss.

**Điểm bắt đầu:** Địa điểm tế đàn trong Khu rừng 2\.

NPC trả nhiệm vụ: Không có NPC trả nhiệm vụ; hoàn thành khi Mộc Hươu xuất hiện tại đấu trường Boss.

NPC nhận nhiệm vụ: Không nhận từ NPC; sự kiện được kích hoạt khi MQ-MOC-04A và MQ-MOC-04B đều hoàn thành.

Điều kiện mở khóa: MQ-MOC-04A và MQ-MOC-04B đều hoàn thành.

Mục tiêu:

· Kiểm tra MQ-MOC-04A đã hoàn thành (3 dấu vết).

· Kiểm tra MQ-MOC-04B đã hoàn thành (tế đàn được kích hoạt).

· Khi cả hai điều kiện đạt, kích hoạt sự kiện Mộc Hươu xuất hiện.

· Di chuyển đến đấu trường Boss.

Điều kiện hoàn thành: MQ-MOC-04A và MQ-MOC-04B đều hoàn thành; sự kiện Mộc Hươu xuất hiện tại đấu trường Boss được kích hoạt.

**Phần thưởng / mở khóa:** Mở trận Boss Mộc Hươu.

Điểm kế tiếp: Đấu trường Boss Mộc Hươu (7).

## **4.8. MQ-MOC-06 – Đối đầu Mộc Hươu**

**Mục đích:** Kết thúc mối đe dọa trực tiếp từ Mộc Hươu và hoàn thành thử thách chính của Mộc Thành.

**Điểm bắt đầu:** Đấu trường Boss trong Khu rừng 2\.

NPC trả nhiệm vụ: Chủ thành tại Mộc Thành (sau khi người chơi quay về báo cáo).

NPC nhận nhiệm vụ: Không nhận từ NPC; bắt đầu tại đấu trường khi Mộc Hươu xuất hiện.

Điều kiện mở khóa: Hoàn thành MQ-MOC-05 – Triệu hiện Mộc Hươu.

Mục tiêu:

· Tiếp cận đấu trường sau khi Mộc Hươu xuất hiện.

· Đánh bại Mộc Hươu.

· Quay lại Mộc Thành để báo cáo với chủ thành.

Điều kiện hoàn thành: Mộc Hươu bị đánh bại. Người chơi quay lại Mộc Thành để bắt đầu bước báo cáo và nhận phần thưởng ở MQ-MOC-07.

**Phần thưởng / mở khóa:** Đủ điều kiện nhận Mảnh chìa khóa Mộc sau khi báo cáo.

Điểm kế tiếp: Mộc Thành (5), gặp Chủ thành để báo cáo và nhận Mảnh chìa khóa Mộc.

**Ghi chú thiết kế:** Mộc Hươu là linh thú bảo hộ bị chọc giận bởi nạn chặt phá rừng. Đánh bại nó chỉ chấm dứt mối nguy trước mắt, không tự động phục hồi hệ sinh thái.

## **4.9. MQ-MOC-07 – Nhận Mảnh chìa khóa Mộc**

**Mục đích:** Trao phần thưởng cốt truyện và mở đường tiến đến khu vực tiếp theo.

**Điểm bắt đầu:** Tòa thành chính tại Mộc Thành.

NPC trả nhiệm vụ: Chủ thành.

NPC nhận nhiệm vụ: Chủ thành; tiếp tục sau khi người chơi báo cáo đã đánh bại Mộc Hươu.

Điều kiện mở khóa: Hoàn thành MQ-MOC-06 – Đối đầu Mộc Hươu và quay lại Mộc Thành để báo cáo với Chủ thành.

Mục tiêu:

· Quay lại gặp chủ thành.

· Báo cáo việc Mộc Hươu đã bị đánh bại.

· Nghe chủ thành xác nhận kết quả và trao Mảnh chìa khóa Mộc.

**Điều kiện hoàn thành:** Người chơi nhận được Mảnh chìa khóa Mộc.

**Phần thưởng / mở khóa:** Mảnh chìa khóa Mộc; mở tiến trình sang khu vực tiếp theo.

Điểm kế tiếp: Khu vực nguyên tố tiếp theo (chưa xác định trong tài liệu).

# **5\. Logic mở khóa và trạng thái nhiệm vụ**

| Quest ID | Tên | Điều kiện | Flag / kết quả |
| :---- | :---- | :---- | :---- |
| MQ-MOC-04A | Dấu vết Mộc Hươu | Thu thập đủ 3 dấu vết | moc\_huu\_traces\_complete \= true |
| MQ-MOC-04B | Dựng tế đàn | Đủ vật phẩm và kích hoạt tế đàn | moc\_huu\_altar\_complete \= true |
| MQ-MOC-05 | Mộc Hươu xuất hiện | 04A hoàn thành AND 04B hoàn thành | Spawn Boss Mộc Hươu |
| MQ-MOC-06 | Boss bị đánh bại | Mộc Hươu bị đánh bại | moc\_huu\_defeated \= true |
| MQ-MOC-07 | Nhận chìa khóa | Báo cáo với chủ thành | Grant Mảnh chìa khóa Mộc |

# **6\. Danh sách node / địa điểm**

| Node | Địa điểm | Vai trò |
| :---- | :---- | :---- |
| 1 | Làng Tân Thủ | Điểm bắt đầu; gặp thực thể và nhận hướng dẫn. |
| 2 | Tuyến đường đến Làng Giao Thương | Gặp Ong rừng và giải cứu thương đội. |
| 3 | Làng Giao Thương | Dọn Ong trước cổng; nhận/trả nhiệm vụ Ong chúa. |
| 4 | Khu vực 1 / Tổ Ong chúa | Địa điểm mini-boss Ong chúa. |
| M | Chưa xác định | Node M có trong sơ đồ 3 → 4, M; cần xác nhận là địa điểm, NPC hay nội dung phụ. |
| 5 | Mộc Thành | Gặp chủ thành; nhận nhiệm vụ Mộc Hươu; mua vật phẩm tế lễ; nhận chìa khóa. |
| 6 | Khu rừng 2 / Khu vực điều tra và tế đàn | Tìm ba dấu vết và dựng tế đàn. |
| 7 | Đấu trường Boss Mộc Hươu | Mộc Hươu xuất hiện sau khi hoàn thành hai nhiệm vụ điều kiện. |
| 8 | Nhánh/điểm phụ gắn với trận Boss | Chưa có mô tả riêng trong luồng hiện tại; giữ node để khớp sơ đồ 6 → 7,8. |

# **7\. Hạng mục cần chốt thêm**

· Xác định node M trong luồng 3 → 4, M.

· Xác định node 8 trong luồng 6 → 7,8: nhánh phụ, điểm tương tác hay một phần của đấu trường Boss?

· Chốt danh sách, số lượng và giá vật phẩm tế lễ; xác định NPC/cửa hàng bán.

· Chốt vị trí cụ thể của ba dấu vết Mộc Hươu trong Khu rừng 2\.

· Quyết định nghi lễ tự kích hoạt khi đủ điều kiện hay người chơi phải tương tác thủ công.

· Xác định phần thưởng phụ từ Ong chúa và các nhiệm vụ trên đường đi.

# **8\. Bổ sung Quest chính – Chuẩn bị lễ vật Mộc Hươu**

Để quá trình triệu hiện Mộc Hươu có thêm thời lượng khám phá và chiến đấu, phần chuẩn bị tế đàn được mở rộng thành chuỗi nhiệm vụ thu thập nguyên liệu. Người chơi cần tìm thảo dược trong rừng, săn các sinh vật bị ảnh hưởng bởi năng lượng tha hóa và nhờ NPC chuẩn bị lễ vật. Các nhiệm vụ này là một phần của tuyến chính, nhưng có thể được thực hiện song song với nhiệm vụ truy tìm dấu vết Mộc Hươu.

## **8.1. MQ-MOC-04C – Thu thập thảo dược thanh tẩy**

**Mục đích:** Thu thập thành phần thực vật cần thiết để làm dịu năng lượng tha hóa quanh khu vực tế đàn.

**Điểm bắt đầu:** Mộc Thành, sau khi Chủ thành cho phép người chơi vào Khu rừng 2\.

**NPC nhận nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành (NPC mới, có thể đặt gần khu vực buôn bán vật phẩm tế lễ).

**NPC trả nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-03 – Xin phép vào Khu rừng 2\.

**Mục tiêu:** 1\. Tiến vào Khu rừng 2\.  
2\. Tìm và thu thập 3 Nhánh Thanh Diệp mọc tại các khoảng rừng còn xanh.  
3\. Thu thập 2 Hoa Nguyệt Lộ ở những khu vực có ánh sáng lọt qua tán cây.  
4\. Quay lại giao nguyên liệu cho người phụ trách nghi lễ.

**Điều kiện hoàn thành:** Giao đủ 3 Nhánh Thanh Diệp và 2 Hoa Nguyệt Lộ cho NPC.

**Phần thưởng / mở khóa:** Mở nguyên liệu thực vật cho lễ vật Mộc; cập nhật tiến độ chuẩn bị tế đàn.

**Ghi chú thiết kế:** Tên và số lượng nguyên liệu là đề xuất. Có thể đặt chúng ở các nhánh đường phụ để khuyến khích khám phá, nhưng không nên yêu cầu người chơi đi vào khu vực chưa mở khóa.

## **8.2. MQ-MOC-04D – Săn sinh vật mang năng lượng tha hóa**

**Mục đích:** Bổ sung thử thách chiến đấu và thu thập thành phần năng lượng cần thiết để ổn định lễ vật.

**Điểm bắt đầu:** Mộc Thành hoặc rìa Khu rừng 2\.

**NPC nhận nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành.

**NPC trả nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-03 – Xin phép vào Khu rừng 2\.

**Mục tiêu:** 1\. Đánh bại 3 Sói Rễ Cây và thu thập 3 Mảnh Rễ Tha Hóa.  
2\. Đánh bại 2 Bọ Giáp Mộc và thu thập 2 Tinh Thể Sinh Trưởng.  
3\. Mang các nguyên liệu thu được trở về cho người phụ trách nghi lễ.

**Điều kiện hoàn thành:** Giao đủ 3 Mảnh Rễ Tha Hóa và 2 Tinh Thể Sinh Trưởng.

**Phần thưởng / mở khóa:** Mở thành phần năng lượng cho lễ vật Mộc; cập nhật tiến độ chuẩn bị tế đàn.

**Ghi chú thiết kế:** Hai loại quái là đề xuất mới, có thể thay bằng quái vật đã có trong game. Nên phân bố chúng ở hai khu vực khác nhau trong Khu rừng 2 để người chơi phải di chuyển và đối mặt với nhiều kiểu kẻ địch.

## **8.3. MQ-MOC-04E – Chế tác lễ vật Mộc**

**Mục đích:** Kết nối các nguyên liệu đã thu thập thành lễ vật hoàn chỉnh dùng trong nghi thức triệu hiện Mộc Hươu.

**Điểm bắt đầu:** Mộc Thành, tại NPC phụ trách nghi lễ.

**NPC nhận nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành.

**NPC trả nhiệm vụ:** Người phụ trách nghi lễ tại Mộc Thành.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-04C và MQ-MOC-04D.

**Mục tiêu:** 1\. Giao đủ thảo dược và nguyên liệu từ quái vật cho NPC.  
2\. Chờ NPC kết hợp nguyên liệu thành Lễ Vật Mộc.  
3\. Nhận Lễ Vật Mộc và mang theo khi tiến vào địa điểm tế đàn trong Khu rừng 2\.

**Điều kiện hoàn thành:** Người chơi nhận được Lễ Vật Mộc.

**Phần thưởng / mở khóa:** Nhận Lễ Vật Mộc; mở điều kiện vật phẩm cho MQ-MOC-04B – Dựng tế đàn.

**Ghi chú thiết kế:** Đây là nhiệm vụ chuẩn bị, không tự kích hoạt nghi thức. Người chơi vẫn phải đến đúng địa điểm và hoàn thành các bước dựng tế đàn của MQ-MOC-04B.

Điều chỉnh liên kết nhiệm vụ chính:  
\+ MQ-MOC-04A – Truy tìm dấu vết Mộc Hươu vẫn được giữ nguyên và có thể thực hiện song song với MQ-MOC-04C, MQ-MOC-04D.  
\+ MQ-MOC-04C và MQ-MOC-04D mở đồng thời sau MQ-MOC-03.  
\+ MQ-MOC-04E chỉ mở sau khi hoàn thành cả MQ-MOC-04C và MQ-MOC-04D.  
\+ MQ-MOC-04B – Dựng tế đàn cần được cập nhật điều kiện vật phẩm: người chơi phải có Lễ Vật Mộc từ MQ-MOC-04E.  
\+ MQ-MOC-05 – Triệu hiện Mộc Hươu chỉ mở khi nhiệm vụ truy tìm dấu vết (MQ-MOC-04A) và dựng tế đàn (MQ-MOC-04B) đều hoàn thành.

# **9\. Side Quest – Mộc Thành**

Các nhiệm vụ phụ trong tài liệu này chỉ được bố trí tại Mộc Thành và Khu rừng 2\. Các nhiệm vụ phụ ở những khu vực khác sẽ được thiết kế riêng sau. Nhiệm vụ phụ không bắt buộc để hoàn thành tuyến nhiệm vụ chính.

## **9.1. SQ-MOC-06 – Thu thập hạt giống rừng**

**Mục đích:** Tạo nhiệm vụ khám phá tại Khu rừng 2 và thể hiện nỗ lực nhỏ của người dân trong việc gìn giữ phần rừng còn lại.

**Điểm bắt đầu:** Khu rừng 2, sau khi Chủ thành cho phép người chơi vào khu vực.

**NPC nhận nhiệm vụ:** Người giữ vườn hoặc người chăm sóc cây tại rìa Khu rừng 2\.

**NPC trả nhiệm vụ:** Người giữ vườn hoặc người chăm sóc cây tại rìa Khu rừng 2\.

**Điều kiện mở khóa:** Hoàn thành MQ-MOC-03 – Xin phép vào Khu rừng 2\.

**Mục tiêu:** 1\. Nói chuyện với người giữ vườn.  
2\. Khám phá các khoảng rừng còn xanh và thu thập 5 hạt giống cây bản địa.  
3\. Quay lại giao hạt giống cho NPC.

**Điều kiện hoàn thành:** Người chơi giao đủ 5 hạt giống.

**Phần thưởng / mở khóa:** Nhận vật phẩm tiêu hao hoặc một ít vàng; có thể mở thêm lời thoại về tình trạng khu rừng.

**Ghi chú thiết kế:** Nhiệm vụ chỉ thể hiện nỗ lực bảo tồn của người dân, không làm khu rừng hồi phục ngay lập tức và không thay đổi kết quả cốt truyện Mộc Hươu.

## **9.2. SQ-MOC-08 – Dụng cụ bị bỏ quên**

**Mục đích:** Bổ sung nhiệm vụ đời sống tại Mộc Thành, giúp thành phố có hoạt động ngoài tuyến nhiệm vụ chính.

**Điểm bắt đầu:** Khu dân cư hoặc khu xưởng thủ công tại Mộc Thành.

**NPC nhận nhiệm vụ:** Thợ mộc tại Mộc Thành.

**NPC trả nhiệm vụ:** Thợ mộc tại Mộc Thành.

**Điều kiện mở khóa:** Người chơi đã được phép vào Mộc Thành.

**Mục tiêu:** 1\. Nói chuyện với thợ mộc.  
2\. Tìm 3 dụng cụ bị bỏ quên ở các vị trí quanh khu dân cư hoặc gần rìa thành.  
3\. Mang đủ dụng cụ trở lại cho thợ mộc.

**Điều kiện hoàn thành:** Người chơi giao đủ 3 dụng cụ cho thợ mộc.

**Phần thưởng / mở khóa:** Nhận vàng hoặc một vật phẩm chế tạo cơ bản nếu hệ thống chế tạo được triển khai.

**Ghi chú thiết kế:** Các dụng cụ có thể được đặt gần những công trình đang sửa chữa, qua đó làm rõ ảnh hưởng của tình hình bất ổn đến đời sống trong thành.

## **9.3. Phân bố NPC và lưu ý triển khai**

\+ Mộc Thành: Thợ mộc và người phụ trách nghi lễ.

\+ Khu rừng 2: Người giữ vườn/người chăm sóc cây.

\+ Các nhiệm vụ phụ chỉ được bố trí tại Mộc Thành và Khu rừng 2; không khóa tiến trình nhiệm vụ chính.

\+ Số lượng, vị trí vật phẩm và phần thưởng cụ thể là đề xuất ban đầu; cần cân bằng theo kinh tế, thời lượng di chuyển và mật độ quái.

 

\+ Các nhiệm vụ phụ không khóa tiến trình nhiệm vụ chính. Người chơi có thể hoàn thành chúng độc lập khi đáp ứng điều kiện mở khóa.

\+ Số lượng, vị trí vật phẩm và phần thưởng cụ thể là đề xuất ban đầu; cần cân bằng theo kinh tế, thời lượng di chuyển và mật độ quái trong game.

