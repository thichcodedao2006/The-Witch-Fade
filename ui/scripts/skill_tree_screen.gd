## Sổ phù thủy – trang Kỹ năng: vòng Ngũ hành (trái), cây kỹ năng của hệ đang chọn (phải, cuộn dọc),
## thanh kỹ năng 4 ô (kéo thả), bảng thông tin khi rê chuột.
## Mọi luật (điểm, điều kiện mở, gắn ô) nằm ở SkillTreeBinder; trang này chỉ hiển thị và phát signal.
extends Control
class_name TWFSkillTree

signal element_selected(element: String)
signal element_unlock_requested(element: String)
signal node_unlock_requested(node: TWFSkillNode)
signal node_basic_requested(node: TWFSkillNode)
signal loadout_drop(slot_index: int, skill_id: StringName)
signal loadout_clear(slot_index: int)
signal tab_changed(tab_name: String)
signal closed

const ELEMS := ["moc", "hoa", "tho", "kim", "thuy"]
const ELEM_NAME := {"moc": "Mộc", "hoa": "Hỏa", "tho": "Thổ", "kim": "Kim", "thuy": "Thủy"}

@onready var book: TWFBookFrame = $Book
@onready var title: Label = $Right/Title
@onready var points_label: Label = $Right/Points/Value
@onready var tree_host: Control = $Right/Scroll/Trees
@onready var empty_label: Label = $Right/Scroll/Trees/Empty
@onready var tooltip: TWFSkillTooltip = $Tooltip
@onready var preview: TWFSkillPreviewPanel = $Preview
@onready var loadout: Array = [$Right/Loadout/Slot1, $Right/Loadout/Slot2, $Right/Loadout/Slot3, $Right/Loadout/Slot4]

## Binder gán: func(node: TWFSkillNode) -> Dictionary (xem TWFSkillTooltip)
var info_provider: Callable
## Binder gán: func(skill_id: StringName) -> Dictionary
var skill_info_provider: Callable
var current := "moc"
var medallions := {}

func _ready() -> void:
	TWFUI.fit_control_centered(self, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func(): TWFUI.fit_control_centered(self, TWFUI.screen_size(self)))
	book.tab_pressed.connect(func(t: String): tab_changed.emit(t))
	for e in ELEMS:
		var m: TWFElementMedallion = get_node("Left/Wheel/" + e)
		medallions[e] = m
		m.selected.connect(select_element)
		m.unlock_requested.connect(func(el: String): element_unlock_requested.emit(el))
	for n in all_nodes():
		n.unlock_requested.connect(func(node: TWFSkillNode): node_unlock_requested.emit(node))
		n.basic_requested.connect(func(node: TWFSkillNode): node_basic_requested.emit(node))
		n.hovered.connect(_on_node_hover)
	for s in loadout:
		s.skill_dropped.connect(func(i: int, id: StringName): loadout_drop.emit(i, id))
		s.clear_requested.connect(func(i: int): loadout_clear.emit(i))
		s.hovered.connect(_on_slot_hover)
	tooltip.visible = false
	tooltip.companion = preview
	tooltip.preview_requested.connect(_on_preview_requested)
	tooltip.visibility_changed.connect(func():
		if not tooltip.visible: preview.close())
	select_element(current)

## Mọi nút của mọi cây.
func all_nodes() -> Array:
	var out: Array = []
	for t in tree_host.get_children():
		for c in t.get_children():
			if c is TWFSkillNode:
				out.append(c)
	return out

func nodes_of(element: String) -> Array:
	var t := tree_host.get_node_or_null("Tree_" + element)
	if t == null:
		return []
	return t.get_children().filter(func(c): return c is TWFSkillNode)

func select_element(element: String) -> void:
	if medallions.has(element) and medallions[element].state == TWFElementMedallion.State.LOCKED:
		return
	current = element
	for e in medallions:
		var m: TWFElementMedallion = medallions[e]
		if m.state != TWFElementMedallion.State.LOCKED:
			m.set_state(TWFElementMedallion.State.SELECTED if e == element else TWFElementMedallion.State.UNLOCKED)
	title.text = "Cây kỹ năng %s" % ELEM_NAME.get(element, "")
	var has_tree := false
	for t in tree_host.get_children():
		if t.name.begins_with("Tree_"):
			t.visible = t.name == "Tree_" + element
			has_tree = has_tree or t.visible
	empty_label.visible = not has_tree
	element_selected.emit(element)

func set_element_state(element: String, unlocked: bool, can_unlock: bool) -> void:
	var m: TWFElementMedallion = medallions.get(element)
	if m == null: return
	m.can_unlock = can_unlock
	if not unlocked:
		m.set_state(TWFElementMedallion.State.LOCKED)
	elif m.state == TWFElementMedallion.State.LOCKED:
		m.set_state(TWFElementMedallion.State.SELECTED if element == current else TWFElementMedallion.State.UNLOCKED)

func set_points(n: int) -> void:
	points_label.text = str(n)

func set_loadout(index: int, data: SkillData) -> void:
	loadout[index].set_skill(data)

## Vẽ lại đường nối sau khi binder đổi trạng thái nút.
func redraw_links() -> void:
	for t in tree_host.get_children():
		var l := t.get_node_or_null("Links")
		if l: l.queue_redraw()

func _local(c: Control) -> Vector2:
	return book.control_to_page_local(c, self)

func _on_node_hover(n: TWFSkillNode, on: bool) -> void:
	if not on or not info_provider.is_valid():
		tooltip.request_hide()   # chờ một chút để kịp rê chuột sang bảng
		return
	var node_w := book.control_width_in_page(n, self)
	var at := _local(n) + Vector2(-480, -40)
	if at.x < 910: at.x = _local(n).x + node_w + 26.0
	_show_tooltip(info_provider.call(n), at)

func _on_slot_hover(s: TWFLoadoutSlot, on: bool) -> void:
	if not on or s.skill_id == &"" or not skill_info_provider.is_valid():
		tooltip.request_hide()
		return
	_show_tooltip(skill_info_provider.call(s.skill_id), _local(s) + Vector2(-40, -580))

## Rê sang chiêu khác thì đóng khung xem trước; quay lại đúng chiêu đang xem thì giữ.
func _show_tooltip(info: Dictionary, at: Vector2) -> void:
	if not preview.is_showing(info.get("skill"), info.get("skill_level", 1)):
		preview.close()
	tooltip.show_info(info, at)

## Khung xem trước nằm sát bên phải bảng thông tin, hết chỗ thì sang bên trái.
## Bấm lại khi đang xem đúng chiêu đó: đóng.
func _on_preview_requested(data: SkillData, level: int) -> void:
	if preview.is_showing(data, level):
		preview.close()
		return
	var x := tooltip.position.x + tooltip.size.x
	if x + preview.size.x > size.x - 16.0:
		x = tooltip.position.x - preview.size.x
	preview.open(data, level, Vector2(x, tooltip.position.y))

## Esc không đóng sổ nữa (Esc dành cho Cài đặt). Đóng / mở sổ bằng phím open_book (mặc định Tab) ở TWFWitchBook.
