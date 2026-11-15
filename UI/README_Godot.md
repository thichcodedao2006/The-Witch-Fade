# The Witch Fade – Scene UI cho Godot 4 (khung 1080 × 920)

Đã chạy thử trên Godot 4.3 và 4.7.2, cả trong editor lẫn khi chạy game.

## Cài đặt
1. Xoá thư mục UI cũ (`TheWitchFade_UI_v2` hoặc `UI` bản trước) khỏi project.
2. Chép **cả thư mục `UI`** vào gốc project → `res://UI/`. Không đổi tên thư mục này.
3. *Project Settings → Display → Window*: Viewport Width **1080**, Height **920** (khung thiết kế; kích thước khác vẫn chạy được, UI tự thu phóng vừa khung), Stretch Mode **canvas_items**, Aspect **expand**.
4. Mở `UI/05_Godot/Scenes/Demo/Demo_HUD_KhamPha.tscn`, bấm **F6**.

## Bố cục (khung 1080 × 920, lề 22 px)
| Khối | Anchor | Vị trí · kích thước |
| --- | --- | --- |
| PlayerFrame | trên trái | (22, 22) · 408 × 90 |
| Minimap | trên phải | (889, 22) · 169 × 204 |
| AreaBanner / BossBar | trên giữa | y 118 · 511 / 515 rộng |
| QuestBanner | trên giữa | y 200 |
| QuestTracker | trái, giữa | (22, 388) · 270 rộng |
| Whisper | dưới giữa | ngay trên SkillBar |
| SkillBar | dưới giữa | (300, 790) · 480 × 112 |
| PactGold | dưới trái | (22, 808) · 216 × 90 |
| ToastStack | dưới phải | (813, 658) · 245 rộng, xếp từ dưới lên |
| QuestJournal | toàn khung | cột trái 351 px, khung chi tiết co giãn |

Sprite trong `01_HUD`, `02_Quest` đã thu còn 60 % so với bản 1920×1080 (`TWFUI.K = 0.6`).

## Khung hiển thị (đường xanh trong editor)
- HUD và Sổ nhiệm vụ **luôn nằm gọn trong khung đường xanh** – tức kích thước viewport đặt trong *Project Settings → Display → Window* – cả khi mở scene trong editor lẫn khi chạy game.
- Bố cục thiết kế cho khung 1080 × 920. Nếu khung đường xanh khác kích thước, `TWFUI.fit_control()` thu phóng đồng đều toàn bộ UI cho vừa khung (không méo, không chồng), các khối vẫn bám đúng góc/cạnh.
- Đã đo tự động ở các khung 1080×920, 1152×648 (mặc định Godot), 1280×720, 1920×1080: không khối nào ra ngoài khung, không khối nào chồng nhau.
- `HUD.tscn` và `QuestJournal.tscn` dùng script `@tool` để tính lại ngay trong editor. Đổi kích thước viewport trong Project Settings xong thì đóng/mở lại scene để cập nhật.
- Tắt chế độ tự vừa khung: bỏ chọn `fit_viewport` trên node `HUD`.
- Ô kỹ năng / tuyệt kỹ chạy cả trong editor: phím, mana, icon từng ô hiện đúng khi mở scene.
- Ảnh kiểm tra: `00_Preview/Godot_Editor_*.png` (editor), `00_Preview/Godot_1080x920_*.png` (khi chạy).

## Thư mục `05_Godot`
```
05_Godot/
├── Theme/TWF_Theme.tres          theme chung: font, màu, nút, tab, checkbox, thanh cuộn
├── Scripts/                      21 script (class_name TWF...)
├── Scenes/
│   ├── HUD/HUD.tscn              ★ HUD hoàn chỉnh (CanvasLayer) – thêm vào scene gameplay
│   ├── HUD/…                     các phần con: PlayerFrame, SkillBar, SkillSlot, UltSlot, PactGold,
│   │                             Minimap, QuestTracker, TrackerRow, Toast, AreaBanner, QuestBanner,
│   │                             BossBar, InteractPrompt, EnemyHealthBar, DamageNumber
│   ├── Quest/QuestJournal.tscn   ★ Sổ phù thủy – tab Nhiệm vụ
│   ├── Quest/…                   QuestListItem, ObjectiveRow, RewardChip
│   └── Demo/                     3 cảnh xem thử có dữ liệu mẫu
├── Tools/build_ui.gd             dựng lại toàn bộ scene (đổi tỉ lệ: sửa hằng số K)
└── Demo_Assets/                  ảnh nền minh hoạ + bản đồ mẫu cho minimap (chỉ để demo)
```

## Dùng HUD
Thêm `HUD.tscn` vào scene gameplay (hoặc khai báo làm Autoload), rồi gọi:
```gdscript
@onready var hud: TWFHud = $HUD

hud.set_hp(82, 120)              # máu (≤30% tự bật viền đỏ)
hud.set_mana(46, 80)
hud.set_xp(68)                   # %
hud.set_level(4)
hud.add_status("giap_vo_cay", 8) # giap_vo_cay | roi_troi | cham | bong, đếm ngược tự xoá
hud.set_pact(35, 60)             # năng lượng giao kèo
hud.set_gold(1240)               # hiện "1.240"

hud.skills.start_cooldown(0, 2.4)                          # kỹ năng 1–3 = index 0–2
hud.skills.set_skill_state(1, TWFSkillSlot.State.NO_MANA)  # READY | ACTIVE | NO_MANA
hud.skills.set_ult_charge(100)                             # 0–100, đầy thì phát sáng

hud.toast(icon_texture, "+35 tiền")                                  # góc phải dưới, tối đa 4
hud.toast(icon, "+1 Tinh thể mana", "Năng lượng giao kèo 35 / 60", "pact")
hud.show_area("KHU VỰC MỚI", "Làng Hệ Mộc")
hud.show_quest_banner("new", "Lá thư không người nhận", "Nhận từ: Người đưa thư")  # new | update | done | pre
hud.whisper("Thêm một linh hồn nữa thôi…")

hud.tracker.set_quest("Nhiệm vụ chính", "Dấu vết của Tòa dị giáo", [
    {"text": "Tìm trang nhật ký bị đốt", "progress": "2 / 3"},
    {"text": "Gặp người gác đền", "done": true, "pre": true}])

hud.prompt.show_for(npc_node3d, "Nói chuyện", "Bà lão bán thuốc")   # bám theo NPC 3D
hud.prompt.hide()

hud.boss.show_boss("Thẩm phán Rễ Đen", [70, 30]); hud.boss.set_hp(57, 100); hud.boss.set_armor(60)

hud.spawn_damage(enemy.global_position + Vector3.UP * 2, 48, "khac_che")  # thuong | khac_che | chi_mang | bi_tru | hoi_mau
var bar := hud.create_enemy_bar(enemy)   # thanh máu trên đầu quái, tự ẩn sau 3 giây
bar.damage(hp, max_hp)
```
### Minimap
```gdscript
hud.minimap.map_texture = preload("res://map_lang_he_moc.png")   # ảnh bản đồ nhìn từ trên xuống
hud.minimap.world_rect = Rect2(-64, -36, 128, 72)  # vùng thế giới (x, z, rộng, sâu – mét) mà ảnh phủ
hud.minimap.set_player_position(Vector2(player.global_position.x, player.global_position.z))
hud.minimap.set_marker("npc_1", "quest_npc", Vector2(x, z))   # objective | quest_npc | checkpoint | enemy
hud.minimap.set_area_name("Làng Hệ Mộc")
```
Nút + / − phóng to, thu nhỏ (giới hạn 0,5–3). Ảnh bản đồ được cắt tròn bằng `HUD_Minimap_Mask` (Clip Children).

## Dùng Sổ phù thủy – Nhiệm vụ
```gdscript
var journal: TWFQuestJournal = preload("res://UI/05_Godot/Scenes/Quest/QuestJournal.tscn").instantiate()
add_child(journal)
journal.set_quests(quests)   # cấu trúc dữ liệu: xem đầu file Scripts/quest_journal.gd hoặc Demo/demo_quest.gd
journal.track_toggled.connect(func(id, on): ...)   # chỉ theo dõi 1 nhiệm vụ một lúc
journal.mark_on_map.connect(func(id): ...)
journal.open_documents.connect(func(id): ...)
journal.tab_changed.connect(func(tab): ...)        # Túi đồ, Kỹ năng, Bản đồ… (chưa làm nội dung)
journal.closed.connect(func(): journal.queue_free())   # Esc
```
Bộ lọc Tất cả / Chính / Phụ / Đã xong, ô nhiệm vụ đổi khung theo trạng thái (đang chọn, NPC đã chết, đã xong).

## Ghi chú
- Chân dung nhân vật đang là icon giữ chỗ (`PlayerFrame/Portrait/Image`) – thay bằng ảnh thật.
- Toàn bộ chữ do engine vẽ bằng font trong `04_Fonts`, sửa trực tiếp trong scene hoặc qua code.
- Các node nền đặt Mouse Filter = Ignore để không chặn input gameplay; chỉ nút minimap và Sổ phù thủy nhận chuột.
- Phím (Q/E đổi tab, T theo dõi, M bản đồ, phím 1–3, R, Space) mới hiển thị trên UI; cần tự gán trong Input Map.
