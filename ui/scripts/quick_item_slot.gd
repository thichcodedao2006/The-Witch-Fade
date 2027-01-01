## Một ô dùng nhanh vật phẩm (Q / E). Dùng chung cho HUD và trang Túi đồ trong Sổ.
## - Kéo vật phẩm tiêu hao từ túi đồ thả vào để gán; kéo giữa 2 ô để đổi chỗ.
## - Chuột phải: gỡ vật phẩm khỏi ô. Chuột trái: phát use_requested (HUD dùng ngay).
## Tự đọc dữ liệu từ QuickSlots + ItemInventory, không cần binder đổ dữ liệu.
extends Control
class_name TWFQuickItemSlot

signal use_requested(slot_index: int)

const FALLBACK_ICON := "res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Icon_Bag.png"

@export_range(0, 1) var slot_index := 0
## Cỡ chữ phím (Q / E) và số lượng — chỉnh theo kích thước ô.
@export var key_font_size := 20
@export var count_font_size := 20

@onready var icon_rect: TextureRect = $Icon
@onready var cooldown_layer: Control = $Cooldown
@onready var cooldown_label: Label = $CooldownLabel
@onready var count_label: Label = $Count
@onready var key_label: Label = $Key/Label
@onready var drop_fx: Control = $Drop
@onready var tip: Control = $Tip
@onready var tip_title: Label = $Tip/VBox/Title
@onready var tip_hint: Label = $Tip/VBox/Hint

var item_id: StringName = &""
var _inventory: ItemInventory = null
var _cd_ratio := 0.0


func _ready() -> void:
	drop_fx.visible = false
	tip.visible = false
	mouse_entered.connect(_show_tip)
	key_label.add_theme_font_size_override("font_size", key_font_size)
	count_label.add_theme_font_size_override("font_size", count_font_size)
	cooldown_label.add_theme_font_size_override("font_size", key_font_size + 4)
	refresh_key_label()
	TWFSettings.add_keybind_listener(_on_keybinds_changed)
	cooldown_layer.draw.connect(_draw_cooldown)
	EventBus.flag_changed.connect(_on_flag_changed)
	# Load save: WorldState.from_dict không phát flag_changed, túi đồ nạp sau HUD
	EventBus.area_change_finished.connect(func(_a): refresh())
	visibility_changed.connect(func():
		tip.visible = false
		refresh())
	refresh.call_deferred()
	mouse_exited.connect(func():
		drop_fx.visible = false
		tip.visible = false)
	refresh()


func _on_keybinds_changed() -> void:
	refresh_key_label()
	refresh()


func refresh_key_label() -> void:
	if not is_node_ready():
		return
	(key_label.get_parent() as CanvasItem).visible = not TWFTouch.is_active()
	var k := TWFSkillSlot.key_label(QuickSlots.ACTIONS[slot_index])
	key_label.text = k if k != "" else ("1" if slot_index == 0 else "2")


func refresh() -> void:
	_bind_inventory()
	item_id = QuickSlots.get_id(slot_index)
	var data := ItemDB.get_item(item_id) if item_id != &"" else null
	if data == null:
		item_id = &""
		icon_rect.visible = false
		count_label.visible = false
		_set_tip("Ô dùng nhanh [%s]" % key_label.text, "Kéo bình thuốc từ Túi đồ vào đây")
		_set_cooldown(0.0)
		return
	icon_rect.visible = true
	icon_rect.texture = data.icon if data.icon else load(FALLBACK_ICON)
	var cnt := _inventory.amount(item_id) if _inventory else 0
	count_label.visible = true
	count_label.text = str(cnt)
	icon_rect.modulate = Color.WHITE if cnt > 0 else Color(0.45, 0.45, 0.45, 0.75)
	count_label.modulate = Color.WHITE if cnt > 0 else Color(1.0, 0.45, 0.4)
	_set_tip("%s ×%d" % [data.display_name, cnt], "[%s] Dùng · Chuột phải: gỡ khỏi ô" % key_label.text)


func _bind_inventory() -> void:
	if _inventory and is_instance_valid(_inventory):
		return
	_inventory = ItemInventory.of_player(get_tree()) if is_inside_tree() else null
	if _inventory and not _inventory.item_changed.is_connected(_on_item_changed):
		_inventory.item_changed.connect(_on_item_changed)


func _on_item_changed(data: ItemData, _total: int, _delta: int) -> void:
	if data and data.id == item_id:
		refresh()


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == QuickSlots.FLAG_PREFIX + str(slot_index):
		refresh()


## Nháy nhẹ khi dùng thành công / thất bại.
func flash(ok: bool) -> void:
	var t := create_tween()
	modulate = Color(1.4, 1.3, 1.0) if ok else Color(1.3, 0.6, 0.55)
	t.tween_property(self, "modulate", Color.WHITE, 0.25)


func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	_set_cooldown(ItemUse.cooldown_ratio(item_id) if item_id != &"" else 0.0)


func _set_cooldown(ratio: float) -> void:
	if is_equal_approx(ratio, _cd_ratio):
		return
	_cd_ratio = ratio
	cooldown_layer.queue_redraw()
	cooldown_label.visible = ratio > 0.0
	if ratio > 0.0:
		cooldown_label.text = "%.1f" % ItemUse.cooldown_left(item_id)


## Vòng hồi: hình quạt tối che phần thời gian còn lại (theo chiều kim đồng hồ từ 12 giờ).
func _draw_cooldown() -> void:
	if _cd_ratio <= 0.0:
		return
	var s := cooldown_layer.size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.5
	var pts := PackedVector2Array([c])
	var steps := 32
	var start := -PI * 0.5
	var sweep := TAU * _cd_ratio
	for i in steps + 1:
		var a := start + sweep * float(i) / steps
		pts.append(c + Vector2(cos(a), sin(a)) * r * 1.42)   # vượt ra ngoài để phủ cả góc vuông
	cooldown_layer.draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.62))


# ---------------- Kéo thả ----------------

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and data.has("item_id") and ItemUse.can_use(StringName(data.item_id))
	drop_fx.visible = ok
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	drop_fx.visible = false
	tip.visible = false
	var id := StringName(data.item_id)
	var from: int = int(data.get("from_quick", -1))
	if from >= 0 and from != slot_index:
		# kéo từ ô dùng nhanh khác: đổi chỗ 2 ô
		var mine := item_id
		QuickSlots.set_id(slot_index, id)
		QuickSlots.set_id(from, mine)
	else:
		QuickSlots.assign(slot_index, id)


func _get_drag_data(_at: Vector2) -> Variant:
	if item_id == &"":
		return null
	var p := TextureRect.new()
	p.texture = icon_rect.texture
	p.texture_filter = icon_rect.texture_filter
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.size = Vector2(64, 64) * get_global_transform_with_canvas().get_scale()
	p.modulate.a = 0.85
	set_drag_preview(p)
	return {"item_id": String(item_id), "from_quick": slot_index}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		drop_fx.visible = false
	elif what == NOTIFICATION_DRAG_BEGIN:
		tip.visible = false


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.pressed:
		return
	# Xử lý lúc nhả chuột để không đụng thao tác kéo
	if mb.button_index == MOUSE_BUTTON_RIGHT and item_id != &"":
		QuickSlots.set_id(slot_index, &"")
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT and item_id != &"":
		use_requested.emit(slot_index)
		accept_event()


## Gợi ý khi rê chuột: khung nhỏ nằm ngay trên ô, vẽ trong cùng hệ toạ độ HUD
## (tooltip mặc định của Godot bị phóng theo viewport gốc 480×270 nên rất to).
func _set_tip(title: String, hint: String) -> void:
	tip_title.text = title
	tip_hint.text = hint
	if tip.visible:
		_show_tip()


func _show_tip() -> void:
	# Cảm ứng không có rê chuột: gợi ý phím hiện ra chỉ che tay
	if TWFTouch.is_active() or get_viewport().gui_is_dragging():
		return
	tip.visible = true
	tip.size = tip.get_combined_minimum_size()
	tip.position = Vector2(0.0, -tip.size.y - 10.0)
