# Sổ chuyện (storybook cutscene) – dựng bằng node thay cho video

Cutscene kể chuyện bằng cuốn sách trên bàn gỗ: tranh minh hoạ rối giấy ở một trang, chữ hiện dần ở trang kia.
Mọi thứ là ảnh + script nên nhẹ (khoảng 8 MB cho cảnh 1, gồm cả âm thanh), sửa chữ / nhịp ngay trong Inspector.
Chạy bằng hệ thống `Cutscene` sẵn có: mỗi node con là một bước, chạy lần lượt từ trên xuống.

## Thử nhanh
- `storybook_full.tscn` – cả 5 cảnh liền mạch (mở bìa → … → cung điện), khoảng 5 phút.
- `storybook_canh1.tscn` … `storybook_canh5.tscn` – từng cảnh chạy riêng (cảnh 2–5 mở sẵn sách ở trang của cảnh đó).
Kéo một file vào map bất kỳ (Cutscene, `play_on_ready = true`) rồi chạy. Bấm Enter / chuột trái để hiện hết đoạn chữ đang viết.

## Cấu trúc
```
scenes/cutscenes/storybook/
├── storybook_full.tscn         cả 5 cảnh liền mạch
├── storybook_canh1..5.tscn     từng cảnh riêng: các bước (node) của cutscene
├── story_book.tscn             sân khấu: bàn gỗ, sách, bìa, nhạc nền (StoryBook, CanvasLayer 40)
├── pages/page_art.tscn         trang tranh (tranh vẽ trong SubViewport 1000×920, cắt theo khung)
├── pages/page_text.tscn        trang chữ
├── arts/                       12 tranh (scene gốc StoryArt, khung 1000×920) – tên animation trong ngoặc:
│   ├── art_corridor   hành lang ngục, lính già đi tuần (linh_tuan_tra, tự chạy)
│   ├── art_hands      chàng ngồi nhìn đôi tay, phép tàn (nhin_tay)
│   ├── art_decree     viên chỉ huy mở cuộn sắc lệnh (mo_sac_lenh)
│   ├── art_bars       chỉ huy bỏ đi, cửa ngục đóng sầm, rung (quay_di)
│   ├── art_ritual     vòng phép cổ hiện ra, không gian méo (vong_phep, nguoc_len)
│   ├── art_entity     xúc tu buông xuống, con mắt mở; trao quả cầu (hien_hinh, da_hien, qua_cau, nhan_qua_cau)
│   ├── art_contract   ánh sáng bùng lên, dấu ấn khế ước (khe_uoc)
│   ├── art_clone      phân thân hiện ra (phan_than, nghi_ngo)
│   ├── art_vanish     biến mất qua vòng phép (bien_mat)
│   ├── art_square     quảng trường hành quyết, đám đông hò reo (vo_oa)
│   └── art_palace     cung điện hoàng hôn, đốm lửa xanh báo thù (lia, than_lua)
└── puppets/                    con rối giấy (StoryPuppet): hero, clone (phân thân), guard, guard_old, commander
scripts/cutscene/storybook/      StoryBook, StoryArtPage, StoryTextPage, StoryParagraph, StoryArt, StoryPuppet,
                                 StoryTorch, StoryScrollSprite, StoryGlyphRing (vòng phép), StoryFx (tia sáng, sóng, xúc tu,
                                 con mắt, đám đông, chim, mây) + 3 shader (mặt nạ khung, nhân màu, bóng rối)
scripts/cutscene/steps/storybook/   các bước dùng trong cutscene (bảng dưới)
assets/cutscenes/storybook/
├── 01_Sach/    bìa, sách nền, khung Royal/Wreath + mặt nạ, hoa văn trang chữ, bàn gỗ
├── 02_Tranh/   lớp nền tranh (COR_ = hành lang, HAN_ = phòng giam, ART_ = dùng chung: sàn, đuốc, hạt giấy, viền tối)
├── 03_Roi/     bộ phận con rối (ROI_<nhân vật>_<bộ phận>.png, 8 px / đơn vị khung xương)
└── 04_AmThanh/ nhạc hộp nhạc (loop), tiếng nền ngục (loop), hiệu ứng (OGG)
```

## Các bước (CutsceneStep)
| Bước | Làm gì | Thuộc tính chính |
|---|---|---|
| `StoryBookStep` | SHOW tạo sân khấu (sách gập) · OPEN lật bìa · CLOSE gập · HIDE mờ dần rồi xoá | `mode`, `duration`, `wait` |
| `StorySpreadStep` | sang cặp trang mới: một trang tranh + một trang chữ trống | `art` (scene tranh), `art_side`, `frame` (ROYAL/WREATH/WOODCUT), `fleuron` (hoa văn ❦ đầu trang), `turn` (false = đặt ngay) |
| `StoryTextStep` | viết một đoạn lên trang chữ (lời dẫn hoặc "Chàng hỏi: “…”") | `text`, `drop_cap`, `chars_per_second` (0 = tự: 20 lời dẫn / 14 có lời thoại), `voice`, `advance` (AUTO/INPUT), `hold`, `talker` (tên con rối mấp máy miệng) |
| `StoryArtStep` | cho tranh đang mở diễn một animation | `animation`, `wait` |
| `StoryFocusStep` | máy quay trượt tới bìa / cả hai trang / trang trái / trang phải | `target`, `duration`, `zoom`, `wait` |
| `StorySoundStep` | SFX một lần, MUSIC / AMBIENCE phát lặp, STOP_* tắt dần | `kind`, `stream`, `volume_db`, `fade`, `delay` |
Dùng chung được `FadeStep`, `WaitStep` (và các bước khác) của hệ thống cũ.

## Làm thêm cảnh mới
1. **Tranh mới:** tạo scene gốc `Node2D` gắn `story_art.gd`, khung 1000×920. Thêm các lớp ảnh, con rối (instance `puppets/*.tscn`),
   và một `AnimationPlayer` tên **Anim** chứa các hành động. Đặt `autoplay` nếu muốn tranh tự chạy khi trang hiện ra.
2. **Con rối:** chỉnh tư thế bằng các góc trong Inspector (xem trực tiếp trong editor). Key các góc này trong Anim để cử động;
   bật `walking` để tự đánh tay chân khi đi. `eyes` đổi biểu cảm mắt (open, down, closed, up, angry, sad, glow với hero),
   `talking` mấp máy miệng, `mark` dấu ấn khế ước, `scroll` cuộn sắc lệnh (commander), `flare` áo choàng xoè.
   Phân thân / biến mất: chỉnh `modulate.a` của con rối.
3. **Cảnh:** nhân bản `storybook_canh1.tscn`, đổi `save_id`, sửa / thêm bước. Chữ sửa thẳng trong `StoryTextStep.text`.
4. **Lồng tiếng:** kéo file voice vào `StoryTextStep.voice` – bước sẽ chờ đọc xong mới sang câu sau.

## Ghi chú
- Toạ độ thiết kế 1920×1080 (TWFUI.fit_control), giống các màn UI khác; trang sách vẽ ở 1336×1496 rồi thu 0.5.
- Bus âm thanh: nhạc `Music`, tiếng động `SFX` (nếu chưa có bus SFX thì phát qua Master).
- Mức âm lượng: nhạc nền -11 dB (ô `volume_db` của bước Music), tiếng bút viết -14 dB (node `Quill` trong story_book.tscn),
  tiếng lật trang -11 dB (StoryBook.turn_to). Chỉnh ở các chỗ đó nếu muốn to/nhỏ hơn.
- `storybook_canh1.tscn` để `play_on_ready = true` và `once = true` (đã xem thì không chiếu lại theo `save_id`). Muốn xem lại khi thử, tắt `once`.
