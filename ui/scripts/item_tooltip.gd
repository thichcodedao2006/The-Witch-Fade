## Bảng thông tin khi rê chuột lên một món trang bị.
extends Control
class_name TWFItemTooltip

const RARITY := {
	"common": ["Thường", "#4a4540", "#a39c90"],
	"rare": ["Hiếm", "#24466c", "#5b86b0"],
	"epic": ["Sử thi", "#4a2e75", "#8566b8"],
	"legendary": ["Huyền thoại", "#6e450a", "#c8902e"],
}
const SLOT_NAME := {"head": "Mũ", "chest": "Giáp", "gloves": "Găng", "boots": "Giày", "ring": "Nhẫn", "amulet": "Dây chuyền"}
const CATEGORY_META := {
	"consumable": ["Vật phẩm tiêu hao", "#24523a"],
	"material": ["Nguyên liệu", "#4a4540"],
	"quest": ["Vật phẩm nhiệm vụ", "#24466c"],
	"key": ["Chìa khóa", "#6e450a"],
}
const INK := Color("#1a120e")
const UP := Color("#24491b")
const DOWN := Color("#74150f")

@onready var header: ColorRect = $Header
@onready var name_label: Label = $Header/Name
@onready var slot_icon: TWFItemSlot = $Icon
@onready var kind_label: Label = $Kind
@onready var level_label: Label = $LevelLine
@onready var req_label: Label = $ReqLine
@onready var lines: VBoxContainer = $Body/Lines
@onready var lore: Label = $Body/Lore
@onready var compare_head: Label = $Body/CompareHead
@onready var compare: VBoxContainer = $Body/Compare
@onready var footer: Label = $Footer

## item: dữ liệu món; compare_lines: [[text, up(bool)]…]; compare_name: món đang mặc ("" = ô trống)
func show_item(item: Dictionary, player_level: int, compare_name: String, compare_lines: Array, at: Vector2) -> void:
	name_label.text = item.get("name", "")
	slot_icon.setup(item)
	var is_eq: bool = item.get("is_equipment", true)
	if is_eq:
		var rk: String = item.get("rarity", "common")
		var r: Array = RARITY.get(rk, RARITY["common"])
		header.color = Color(r[1])
		kind_label.text = "%s · %s" % [r[0], SLOT_NAME.get(item.get("slot", ""), "")]
		kind_label.add_theme_color_override("font_color", Color(r[1]))
		var lv_text := "Cấp vật phẩm %d" % item.get("level", 1)
		if item.get("upgrade", 0) > 0:
			lv_text += " · Nâng cấp +%d" % item.upgrade
		level_label.text = lv_text
		level_label.visible = true
		var req: int = item.get("req_level", 1)
		req_label.text = "Yêu cầu: Cấp %d %s" % [req, "(đủ)" if player_level >= req else "(chưa đủ)"]
		req_label.add_theme_color_override("font_color", UP if player_level >= req else DOWN)
		req_label.visible = true
		_fill(lines, item.get("lines", []).map(func(t): return ["• " + str(t), null]))
		lore.text = item.get("lore", "")
		lore.visible = lore.text != ""
		compare_head.text = ("So với đang mặc: %s" % compare_name) if compare_name != "" else "Ô này đang trống"
		compare_head.visible = not item.get("equipped", false)
		_fill(compare, compare_lines if compare_head.visible else [])
		footer.text = "Chạm: Tùy chọn" if TWFTouch.is_active() \
			else "Chuột trái: Tùy chọn · Chuột phải: %s" % ["Mở khoá" if item.get("locked", false) else "Khoá"]
	else:
		var cat: String = item.get("category", "material")
		var cm: Array = CATEGORY_META.get(cat, CATEGORY_META["material"])
		header.color = Color(cm[1])
		kind_label.text = cm[0]
		kind_label.add_theme_color_override("font_color", Color(cm[1]))
		level_label.text = "Số lượng: %d" % int(item.get("count", 1))
		level_label.visible = true
		var val: int = int(item.get("value", 0))
		if item.get("is_quest", false):
			req_label.text = "Không thể vứt hoặc bán"
			req_label.add_theme_color_override("font_color", Color(cm[1]))
			req_label.visible = true
		elif val > 0:
			req_label.text = "Giá trị: %s vàng" % TWFUI.fmt_int(val)
			req_label.add_theme_color_override("font_color", INK)
			req_label.visible = true
		else:
			req_label.visible = false
		_fill(lines, item.get("lines", []).map(func(t): return ["• " + str(t), null]))
		lore.text = item.get("lore", "")
		lore.visible = lore.text != ""
		compare_head.visible = false
		_fill(compare, [])
		footer.text = "%s: Tùy chọn · Kéo vào ô dùng nhanh" % ["Chạm" if TWFTouch.is_active() else "Chuột trái"] if item.get("can_use", false) else "Vật phẩm trong túi đồ"
	visible = true
	await get_tree().process_frame
	_place(at)

func _fill(box: VBoxContainer, rows: Array) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for row in rows:
		var lb := Label.new()
		lb.theme_type_variation = &"InkBodyBold"
		lb.text = (("↑ " if row[1] else "↓ ") if row[1] != null else "") + str(row[0])
		lb.add_theme_color_override("font_color", INK if row[1] == null else (UP if row[1] else DOWN))
		box.add_child(lb)

## Đặt bảng cạnh điểm neo, không tràn khỏi khung 1920×1080.
func _place(at: Vector2) -> void:
	var p := at
	var parent_size: Vector2 = (get_parent() as Control).size if get_parent() is Control else TWFUI.SCREEN
	if p.x + size.x > parent_size.x - 16:
		p.x = at.x - size.x - 140
	p.y = clampf(p.y, 16, parent_size.y - size.y - 16)
	position = p
