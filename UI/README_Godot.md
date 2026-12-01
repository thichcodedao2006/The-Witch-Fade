# The Witch Fade – UI (bản v7: HUD + Sổ phù thủy)

Khung thiết kế **1920×1080 = 4 × viewport 480×270** của dự án. Mỗi màn có một node gốc được
`TWFUI.fit_control()` thu về đúng khung hiển thị (0,25 khi viewport 480×270), nên tỉ lệ luôn giữ nguyên.
Asset vẽ đúng kích thước khung thiết kế (`TWFUI.K = 1`).

## Thư mục
```
UI/
├── Theme/TWF_Theme.tres         theme chung: font Texturina (nội dung) + Grenze Gotisch (tiêu đề), nút, tab, checkbox, thanh cuộn
├── Scripts/                     script (class_name TWF…) + binder nối gameplay
└── Scenes/
	├── HUD/        HUD.tscn ★ (CanvasLayer, đã có trong levels/level1/Wood.tscn)
	│               Player_Frame, Minimap, Skill_Bar, SkillSlot, Element_Orb, Quest_Tracker, Tracker_Row,
	│               Area_Banner, QuestBanner, Toast, Interact_Prompt, Boss_Bar, Enemy_Health_Bar, Damage_Number
	├── Book/       WitchBook.tscn ★ (gắn sẵn trong HUD.tscn) · Book_Frame.tscn (bìa + tab + gợi ý phím, dùng chung)
	├── Quest/      QuestJournal.tscn (trang Nhiệm vụ) · Quest_List_Item · Objective_Row · Reward_Chip
	├── Equipment/  Equipment.tscn (trang Túi đồ) · Item_Slot · Stat_Row · Item_Tooltip
	└── Skills/     SkillTree.tscn (trang Kỹ năng) · Skill_Node · Element_Medallion · Loadout_Slot ·
					Skill_Tooltip · Unlock_VFX_Skill · Unlock_VFX_Element

assets/ui/
├── Man_00_SoPhuThuy_Chung/   khung sách, tab, phím, nút gỗ, thanh cuộn, tooltip, checkbox, bộ lọc
├── Man_01_HUD/               01_KhungNhanVat · 02_Minimap · 03_ThanhKyNang · 04_TheoDoiNhiemVu ·
│                             05_ThongBao · 06_KeDich_Boss · 07_TuongTac
├── Man_02_SoNhiemVu/         dòng nhiệm vụ, tag Mới, dấu Hoàn thành, icon
├── Man_03_TrangBi/           01_KhungVatPham · 02_OTrong · 03_IconTrangBi · 04_ChiSo · 05_NhanVat
├── Man_04_KyNang/            01_NutCay · 03_NguHanh · 04_ThanhKyNang · 05_Icon · 06_VFX (sprite sheet mở khoá)
└── 04_Fonts/                 + Texturina, Texturina-Italic, GrenzeGotisch (OFL)
```
Thư mục cũ `assets/ui/01_HUD`, `02_Quest`, `03_Icons` không còn được scene mới dùng, trừ
`01_HUD/10_HieuUngManHinh/HUD_Vignette_LowHP.png` (viền đỏ khi máu thấp) và các scene cũ chưa dùng
(`Pact_Gold.tscn`, `Ult_Slot.tscn`).

## Mở Sổ phù thủy
`WitchBook` nằm trong HUD, tự tạm dừng game (GameManager → MENU) khi mở. Phím mặc định
(đổi trong Inspector của node `HUD/WitchBook`, không sửa Input Map):

| Phím | Việc |
|---|---|
| I | Túi đồ (Trang bị) |
| K | Kỹ năng |
| J | Nhiệm vụ |
| Q / E | Đổi trang khi sổ đang mở |
| Esc | Đóng |

Gọi từ code: `hud.book.open("Kỹ năng")`, `hud.book.close()`.

## Binder (cầu nối gameplay ↔ UI)
| Binder | Gắn ở | Đọc / ghi |
|---|---|---|
| `HudBinder` | HUD | Health/Mana/Stamina/Experience, SkillCaster, ItemInventory (tiền), QuestManager, EventBus |
| `QuestJournalBinder` | WitchBook/Journal | QuestDB, QuestManager (theo dõi 1 nhiệm vụ) |
| `EquipmentBinder` | WitchBook/Inventory | StatsComponent, ItemInventory, **EquipmentComponent** (mới) |
| `SkillTreeBinder` | WitchBook/Skills | SkillDB, SkillInventory, SkillCaster (gắn ô), ExperienceComponent (điểm), WorldState |

<<<<<<< HEAD
hud.tracker.set_quest("Nhiệm vụ chính", "Dấu vết của Tòa dị giáo", [
	{"text": "Tìm trang nhật ký bị đốt", "progress": "2 / 3"},
	{"text": "Gặp người gác đền", "done": true, "pre": true}])
=======
### Luật cây kỹ năng (SkillTreeBinder)
- Mỗi nút tốn 1 điểm kỹ năng; giữ chuột trái ~1 giây lên nút "có thể mở" để mở (có hiệu ứng).
- Nút mở được khi nút cha đã học và số điểm đã đầu tư vào hệ ≥ `required_points` của nút.
- Mở khoá → `SkillInventory.add_skill`, Tăng cấp → `SkillInventory.upgrade`,
  Sức mạnh → +8% sát thương hệ (modifier `skill_tree_power_<hệ>` trên StatsComponent).
- Tuyệt kỹ không mua bằng điểm; khi đã có trong SkillInventory thì kéo vào ô 4.
- Kéo skill đã học vào ô 1–3 → `SkillCaster.equip()`; chuột phải để gỡ.
- Hệ Mộc, Hỏa mở sẵn; hệ khác chỉ giữ-để-mở khi WorldState có cờ `skilltree.element.<hệ>.available`.
- Cấu trúc cây nằm trong `SkillTree.tscn` (các node `Tree_moc/…`, sửa `kind / skill_id / required_points / requires` trong Inspector).
>>>>>>> 42ff0c9e1dfddcacfd501cb67f1b59ed21e0f3e3

## Việc cần làm trong Editor
1. **Trang bị:** thêm node `EquipmentComponent` (script `scripts/inventory/equipment_component.gd`) vào `scenes/player/player.tscn`,
   gán `stats` = StatsComponent, `inventory` = ItemInventory. Tạo vật phẩm trang bị: file `.tres` trong `resources/items/`
   dùng script `EquipmentData` (ô, độ hiếm, cấp, danh sách StatModifier).
2. **Icon skill:** nếu SkillData.icon còn trống, UI tự dùng icon vẽ sẵn trong `Man_04_KyNang/05_Icon` (theo id). Gán icon trong `.tres` để thay.
3. (Tuỳ chọn) Thêm `@export var giver_name` và `@export var location` vào QuestData để Sổ nhiệm vụ hiện người giao / địa điểm.
4. Mở dự án một lần để Godot import ảnh/font mới và tạo file `.uid` cho script mới.

## Chưa có trong gameplay (UI hiển thị "—" hoặc 0%)
Chí mạng, Tốc đánh, Giảm hồi chiêu, Kháng theo hệ; nút "Đánh dấu trên bản đồ"/"Xem tài liệu" mới phát signal.

## Lưu ý
`Tools/build_ui.gd` là công cụ dựng bộ UI cũ (khung 1080×920) – **không chạy lại**, sẽ tạo lại scene cũ.
