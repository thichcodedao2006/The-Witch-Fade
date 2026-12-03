**HỆ THỐNG TRẠNG THÁI VÀ TƯƠNG TÁC NGUYÊN TỐ**

*Phạm vi: Hệ Mộc và Hệ Hỏa*

# **1\. Trạng thái Hệ Mộc**

\- Quấn quanh:

\+ Không thể stack.

\+ Làm chậm mục tiêu trong 1 giây:

\+ Quái thường: giảm 20% tốc độ di chuyển.

\+ Mini-boss/Boss: giảm 10% tốc độ di chuyển.

\+ Nếu áp dụng lại khi hiệu ứng còn hiệu lực, thời gian được làm mới.

\+ Không ngăn mục tiêu tấn công hoặc sử dụng kỹ năng.

\- Ngủ:

\+ Không thể stack.

\+ Quái thường: ngủ trong 3 giây; không thể di chuyển, tấn công hoặc sử dụng kỹ năng.

\+ Mini-boss và Boss miễn nhiễm.

\+ Sát thương trực tiếp từ người chơi sẽ phá hiệu ứng Ngủ.

\+ Sát thương theo thời gian từ Độc/Cháy không phá hiệu ứng Ngủ.

\+ Sau khi Ngủ kết thúc, kể cả khi bị phá sớm, quái thường kháng Ngủ trong 3 giây.

\+ Trong thời gian kháng, không thể áp dụng lại Ngủ.

\- Độc:

\+ Stack: 50\.

\+ Gây sát thương mỗi 0,2 giây.

\+ Công thức: Damage \= Số stack Độc × 1 × Chỉ số cộng thêm.

\+ Mỗi stack tồn tại 5 giây và có bộ đếm thời gian riêng; khi hết thời gian, giảm 1 stack.

\+ Mỗi lần áp dụng Độc tạo thêm 1 stack.

\+ Không gián đoạn hành động của mục tiêu.

# **2\. Trạng thái Hệ Hỏa**

\- Cháy:

\+ Stack: 30\.

\+ Gây sát thương mỗi 0,5 giây.

\+ Công thức: Damage \= Số stack Cháy × 3 × Chỉ số cộng thêm.

\+ Mỗi stack tồn tại 4 giây và có bộ đếm thời gian riêng; khi hết thời gian, giảm 1 stack.

\+ Mỗi lần áp dụng Cháy tạo thêm 1 stack.

\+ Không gián đoạn hành động của mục tiêu.

\- Bùng nổ:

\+ Không thể stack.

\+ Gây dame bằng cách kích hoạt toàn bộ stack cháy trên người kẻ địch.

\+ Dame sẽ được gây ra ngay lập tức.

\+ Công thức: Damage \= Số stack cháy × 25 × Chỉ số cộng thêm.

\+ Phạm vi vụ nổ: 3 m.

\+ Sau khi phát nổ, xóa toàn bộ stack cháy.

# **3\. Ma trận tương tác trạng thái**

Dấu X biểu thị cặp trạng thái có tương tác. Ô trống biểu thị không có tương tác được xác định.

| Trạng thái | Quấn quanh | Ngủ | Độc | Cháy | Bùng nổ |
| :---- | ----- | ----- | ----- | ----- | ----- |
| Quấn quanh |  |  |  | X | X |
| Ngủ |  |  |  |  |  |
| Độc |  |  |  | X |  |
| Cháy | X |  | X |  |  |
| Bùng nổ | X | X |  |  |  |

# **4\. Chi tiết tương tác**

\- Quấn quanh \+ Cháy:

\+ Không xóa hiệu ứng Quấn quanh.

\+ Mục tiêu đang chịu Quấn quanh nhận thêm 15% sát thương từ Cháy trong thời gian Quấn quanh còn hiệu lực.

\- Quấn quanh \+ Bùng nổ:

\+ Bùng nổ gây thêm 10% sát thương.

\+ Xóa trạng thái quấn quanh

\+ Cho enemy thêm 10 stack cháy. Trong trường hợp nếu quái đã có cháy trước đó thì sẽ đốt sạch số stack lửa trước khi có hiệu ứng nổ rồi mới thêm 10 stack.

\+ Không xóa hiệu ứng Quấn quanh trước khi phát nổ.

\- Độc \+ Bùng nổ→ Khí độc:

\+ Tạo trạng thái Khí độc; một vùng khí độc sẽ được tạo ra trong bán kính 3m và tồn tại trong 2s.

\+ Đứng trong đó mỗi 0.2s sẽ tích thêm 1 stack độc.

# **5\. Ghi chú quy ước**

\- Ma trận chỉ thể hiện các tương tác giữa 5 trạng thái gốc; Khí độc là trạng thái phản ứng được tạo ra từ Độc \+ Cháy.

\- Các công thức và tỷ lệ trong tài liệu được ghi theo thông số đã thống nhất; chưa bổ sung cơ chế hoặc tương tác ngoài phạm vi này.

\- Công thức stack Khí độc có thể cho kết quả thập phân. Quy tắc làm tròn hoặc cho phép stack thập phân chưa được chốt.