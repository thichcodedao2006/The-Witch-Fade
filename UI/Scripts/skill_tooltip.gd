## Bảng thông tin khi rê chuột lên một nút kỹ năng.
## info = { name, code, header_color(Color), icon, type_line, level_line, status_line, status_good(bool),
##          rows: [[tên, giá trị]…], lv2: String, desc: String, footer: String }
extends Control
class_name TWFSkillTooltip

@onready var header: ColorRect = $Header
@onready var name_label: Label = $Header/Name
@onready var code_label: Label = $Header/Code
@onready var icon: TextureRect = $IconClip/Icon
@onready var type_line: Label = $TypeLine
@onready var level_line: Label = $LevelLine
@onready var status_line: Label = $StatusLine
@onready var rows: GridContainer = $Body/Rows
@onready var lv2: Label = $Body/Lv2
@onready var desc: Label = $Body/Desc
@onready var footer: Label = $Footer

func show_info(info: Dictionary, at: Vector2) -> void:
	header.color = info.get("header_color", Color("#1d3a30"))
	name_label.text = info.get("name", "")
	code_label.text = info.get("code", "")
	icon.texture = info.get("icon")
	type_line.text = info.get("type_line", "")
	level_line.text = info.get("level_line", "")
	status_line.text = info.get("status_line", "")
	status_line.add_theme_color_override("font_color", Color("#24491b") if info.get("status_good", true) else Color("#6e450a"))
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	for r in info.get("rows", []):
		var k := Label.new()
		k.theme_type_variation = &"InkLabelFaded"
		k.text = str(r[0])
		rows.add_child(k)
		var v := Label.new()
		v.theme_type_variation = &"InkBodyBold"
		v.text = str(r[1])
		rows.add_child(v)
	lv2.text = info.get("lv2", "")
	lv2.visible = lv2.text != ""
	desc.text = info.get("desc", "")
	desc.visible = desc.text != ""
	footer.text = info.get("footer", "")
	visible = true
	await get_tree().process_frame
	var p := at
	var limit: Vector2 = (get_parent() as Control).size
	p.x = clampf(p.x, 16, limit.x - size.x - 16)
	p.y = clampf(p.y, 16, limit.y - size.y - 16)
	position = p
