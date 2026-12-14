# Mộc Hươu — bộ chiêu hệ Mộc, 3 giai đoạn

**Mặc định là bộ chiêu sáng tạo hệ Mộc** (tia năng lượng, lá phi đao, hạt ký sinh, bom hạt, lốc cỏ, bão cánh hoa…), dồn ép tăng dần qua 3 giai đoạn. Nút “Bộ chiêu” chuyển về bản cài đặt theo [Moveset_Boss.docx](https://docs.google.com/document/d/15IaxwbrFYTaMIP8BaWw8KcP8e1J_sD7b/edit) (mục “Mộc Hưu”), dựng boss bằng **rig mới** Mộc Hươu GĐ1 Thần Hộ Rừng · GĐ2 tha hóa · GĐ3 Hắc Tinh (rig_mh1–3, 8 hướng) và VFX STAG-00…05 từ [Quái Mộc Thành](https://claude.ai/artifact/DVskQsxxpkVGe3jmeoMVuv). GĐ1 = Phase 1 và GĐ2 = Phase 2 của tài liệu (hồi chiêu, số đợt, thời lượng lấy đúng docx); GĐ3 là bộ chiêu **đề xuất**. Chuyển giai đoạn ở 66% và 33% máu; sát thương, tầm, thời gian trạng thái là **giả định** — xem bảng cuối trang.

**WASD / mũi tên** di chuyển · **Space** lướt (bất tử 0,3 s) · **J** hoặc **bấm chuột** bắn Tàn Lửa · **P** tạm dừng. Bấm vào đấu trường để bàn phím nhận lệnh.

## Bộ chiêu sáng tạo hệ Mộc (mặc định)

Thiết kế tự do, lấy cảm hứng cơ chế từ các chiêu hệ cỏ của Pokémon và Palworld (tên tham khảo ghi theo trí nhớ, chưa đối chiếu nguồn). Tên, hình và VFX trong game là của mình; màu GĐ1 dùng token Bảng màu hệ Cỏ, GĐ2 pha màu tha hóa, GĐ3 dùng màu ngọc Hắc Tinh. Mọi số liệu là đề xuất.

| GĐ | Chiêu | Cơ chế | Hồi chiêu | Cảm hứng |
| --- | --- | --- | --- | --- |

## Animation & VFX theo chiêu

| Chiêu | Animation boss | VFX |
| --- | --- | --- |
| Quét Gạc Lá · Húc sừng · Húc + giậm | antler_swipe (+ root_summon) | Lưỡi liềm quét gạc có lá văng · trúng đòn · nổ đất + nện đất |
| Lá Phi Đao · Lá Hồi Chuyển · Ba/Năm gai gỗ | antler_swipe | Lốc lá quanh thân · lá bay từ giữa hai gạc, gai gỗ bắn từ miệng (có vệt) |
| Hạt Ký Sinh · Bom Hạt | throw | Hạt ném vòng cung từ đỉnh đầu · rễ quấn chân · vỏ hạt nảy mầm rồi nổ bào tử |
| Tia Thái Dương (3 bản) · Tia Truy Kích | shockwave → beam | Tụ năng lượng giữa hai gạc → tia lớn bắn từ đỉnh đầu |
| Bào Tử Ngủ · Phấn Hoa Mê Hoặc | shockwave → beam | Bào tử phun từ miệng / phấn phun từ đỉnh đầu · vỏ hạt bào tử · màn phấn sát đất · Z bay |
| Giậm Rễ Gai · Giậm chân · Dậm Liên Hoàn · Rễ thẳng/Truy Đuổi · Rừng Gai | root_summon | Tia từ miệng chạy dọc đường rễ → cụm gai gỗ trồi (vạch báo, mọc, rút) · nện đất |
| Súng Máy Hạt · Hút Sinh Lực | beam | Hạt xả từ miệng có vệt · dây hút từ miệng |
| Lốc Cỏ | enrage | Lốc cỏ cuốn lá |
| Hố Đen Mầm / Hắc Tinh · Sao Băng Lõi | shockwave → throw | Khối năng lượng bay từ đỉnh đầu · đĩa hố đen · nổ năng lượng khi sập |
| Mạch Năng Lượng Nổ | shockwave (giữ) | Nổ năng lượng giữa hai gạc mỗi nhịp + vòng sóng |
| Sừng Cổ Thụ · Bách Mộc · Xung Kích Hắc Tinh | charge_windup → charge → skid | Làn báo lao có mũi tên chạy · bụi khi lao · nện đất khi phanh |
| Bước Nhảy Hắc Tinh | leap | Nện đất lớn khi tiếp đất |
| Gai Đất Hắc Tinh · Lồng Rễ · Rễ lan | enrage / shockwave | Tia từ đỉnh đầu → gai pha lê / gai rễ trồi |
| Mưa Gai · Lõi Hắc Tinh | enrage | Nổ sáng ở đỉnh đầu → sao/gai rơi từ trên cao |
| Siêu Tân Tinh · Thái Dương Hắc Tinh · Tia Hắc Tinh | enrage / shockwave | Hố đen + thái dương bùng sáng giữa hai gạc · Siêu Tân Tinh nổ toàn sân |
| Độc Hoa · Mê Hoặc Hắc Tinh · Khu Rừng Trỗi Dậy | root_summon / shockwave / enrage | Tia từ đỉnh đầu → hoa độc nở, vùng độc · tường rễ |
| Chuyển giai đoạn | enrage | Sóng gầm từ miệng · lá rụng từ đỉnh đầu · cột sáng |
| Boss trúng Tàn Lửa khi đứng/đi · gục | hurt · death | — |

## Thông số đang chạy

| Thông số | Giá trị | Nguồn |
| --- | --- | --- |

Ghi chú: **animation boss đã làm lại theo từng chiêu** bằng thư viện [mh_anim.js](mh_anim.js) (dùng chung với trang sprite Quái Mộc Thành): 15 animation × 8 hướng — idle, paw, walk (đi 4 nhịp), charge_windup (cúi gạc + cào đất giữ tới khi lao), charge (phi nước đại), skid (phanh sau cú lao), antler_swipe (khung trúng 0,2 s), root_summon (chồm–nện, chạm đất 0,45 s), shockwave (niệm phép, giữ rung), beam (đẩy đầu bắn tia, giật lùi), throw (hất gạc ném hạt, nhả 0,25 s), enrage (chồm gầm), leap (nhún–bay–tiếp đất 1,1 s), hurt, death. Bảng dưới ghi chiêu nào dùng animation nào. **VFX vẽ lại toàn bộ bằng code pixel art** ([mh_vfx.js](mh_vfx.js), dùng chung với trang Quái Mộc Thành; không còn dùng sprite STAG/pixelfx), to hơn khoảng 1,35–2 lần, bảng màu theo giai đoạn. **Mọi chiêu phát ra từ miệng hoặc từ đỉnh đầu giữa hai gạc** (điểm lấy từ rig theo 8 hướng): tia, phấn, bào tử, đạn lá/hạt/cánh hoa, khối năng lượng, hố đen bắn ra từ đó; chiêu mọc dưới đất (rễ, gai, hoa, bụi dây leo, gai pha lê) có tia gọi chiêu bay từ miệng/đỉnh đầu tới chỗ sắp mọc; giậm chân vẫn từ móng nhưng có tia từ miệng đánh dấu điểm giậm. Sợi linh khí từ mắt và 24 tia Cursed Glow ở ngọc ngực (GĐ3) vẽ bằng code theo mô tả trong rig.json; ngọc ngực giờ chỉ là trang trí, năng lượng phát từ giữa hai gạc. Tên trong docx là “Mộc Hưu”, art-spec dùng “Mộc Hươu” — cần chốt một tên. Màu tha hóa/độc dùng hex blight-\* đề xuất trong art-spec, chưa có trong tokens.json. Phù thủy chỉ có sheet idle nên khi chạy vẫn dùng idle.