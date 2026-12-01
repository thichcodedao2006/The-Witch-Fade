## Khung "Sổ phù thủy" dùng chung cho các trang (Túi đồ, Kỹ năng, Nhiệm vụ…):
## bìa da + 2 trang giấy, thanh tab, phím Q/E và dòng gợi ý phím ở chân trang.
extends Control
class_name TWFBookFrame

signal tab_pressed(tab_name: String)

## Tên tab đang mở (trùng chữ trên nút tab).
@export var active_tab := "Nhiệm vụ":
	set(v):
		active_tab = v
		if is_node_ready(): _refresh_tabs()
@export var show_ribbon := false:
	set(v):
		show_ribbon = v
		if is_node_ready(): $Ribbon.visible = v
## Gợi ý chân trang, mỗi dòng "Phím|Việc làm", vd "Esc|Đóng". Tối đa 6.
@export var hints: PackedStringArray = ["Esc|Đóng", "Q / E|Đổi tab"]:
	set(v):
		hints = v
		if is_node_ready(): _refresh_hints()
## Các tab chưa có nội dung (bấm không có tác dụng).
@export var disabled_tabs: PackedStringArray = ["Bản đồ", "Tài liệu"]

@onready var _tabs: HBoxContainer = $Tabs
@onready var _hints: HBoxContainer = $Footer

func _ready() -> void:
	$Ribbon.visible = show_ribbon
	for b in _tabs.get_children():
		var btn := b as Button
		if btn == null:
			continue
		btn.disabled = btn.text in disabled_tabs
		btn.pressed.connect(_on_tab.bind(btn))
	_refresh_tabs()
	_refresh_hints()

func _on_tab(btn: Button) -> void:
	btn.set_pressed_no_signal(btn.text == active_tab)
	if btn.text != active_tab:
		tab_pressed.emit(btn.text)

func tab_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for b in _tabs.get_children():
		var btn := b as Button
		if btn and not btn.disabled:
			out.append(btn.text)
	return out

func _refresh_tabs() -> void:
	for b in _tabs.get_children():
		var btn := b as Button
		if btn:
			btn.set_pressed_no_signal(btn.text == active_tab)

func _refresh_hints() -> void:
	var slots := _hints.get_children()
	for i in slots.size():
		var slot := slots[i] as Control
		if i >= hints.size():
			slot.visible = false
			continue
		var parts := hints[i].split("|")
		slot.visible = true
		(slot.get_node("Key/Label") as Label).text = parts[0]
		(slot.get_node("Text") as Label).text = parts[1] if parts.size() > 1 else ""
