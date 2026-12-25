## Một ô vật phẩm (lưới túi đồ hoặc 6 ô trang bị quanh nhân vật).
## item: Dictionary (xem TWFEquipmentScreen) hoặc {} = ô trống.
extends Control
class_name TWFItemSlot

signal clicked(slot: TWFItemSlot, button: MouseButton)
signal hovered(slot: TWFItemSlot, on: bool)

const DIR := "res://assets/ui/Man_03_TrangBi/"
const RARITY_FILE := {"common": "Thuong", "rare": "Hiem", "epic": "SuThi", "legendary": "HuyenThoai"}
const SLOT_FILE := {"head": "Mu", "chest": "Giap", "gloves": "Gang", "boots": "Giay", "ring": "Nhan", "amulet": "DayChuyen"}

## Ô trang bị quanh nhân vật: hiện bóng mờ của loại đồ khi trống.
@export_enum("none", "head", "chest", "gloves", "boots", "ring", "amulet") var ghost_slot := "none"

@onready var well: TextureRect = $Well
@onready var icon: TextureRect = $Icon
@onready var ghost: TextureRect = $Ghost
@onready var frame: TextureRect = $Frame
@onready var hover_fx: Control = $Hover
@onready var level_box: Control = $Level
@onready var level_label: Label = $Level/Label
@onready var badge_equipped: Control = $Equipped
@onready var badge_lock: Control = $Lock
@onready var badge_new: Control = $New

var item: Dictionary = {}
var _new_tween: Tween

func _ready() -> void:
	mouse_entered.connect(func(): hover_fx.visible = true; hovered.emit(self, true))
	mouse_exited.connect(func(): hover_fx.visible = false; hovered.emit(self, false))
	hover_fx.visible = false
	setup(item)

func setup(p_item: Dictionary) -> void:
	item = p_item
	if not is_node_ready():
		return
	var empty := item.is_empty()
	var rk: String = item.get("rarity", "")
	well.texture = load(DIR + "01_KhungVatPham/Item_Well%s.png" % ("" if empty or rk == "" else "_" + RARITY_FILE[rk]))
	frame.texture = load(DIR + "01_KhungVatPham/Item_Frame_%s.png" % ("Empty" if empty else RARITY_FILE.get(rk, "Thuong")))
	icon.visible = not empty
	if not empty:
		var tex: Texture2D = item.get("icon")
		if tex:
			icon.texture = tex
		elif item.get("is_equipment", true):
			icon.texture = load(DIR + "03_IconTrangBi/Icon_Item_%s.png" % SLOT_FILE.get(item.get("slot", "head"), "Mu"))
		else:
			icon.texture = load("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Icon_Bag.png")
	ghost.visible = empty and ghost_slot != "none" and SLOT_FILE.has(ghost_slot)
	if ghost.visible:
		ghost.texture = load(DIR + "02_OTrong/Slot_Ghost_%s.png" % SLOT_FILE[ghost_slot])
	if empty:
		level_box.visible = false
	elif item.get("is_equipment", true):
		level_box.visible = item.has("level")
		level_label.text = str(item.get("level", ""))
	else:
		var cnt: int = int(item.get("count", 1))
		level_box.visible = cnt > 1
		level_label.text = "x%d" % cnt
	badge_equipped.visible = item.get("equipped", false) and ghost_slot == "none"
	badge_lock.visible = item.get("locked", false)
	_set_new_badge(not empty and item.get("new", false))

func _set_new_badge(on: bool) -> void:
	if _new_tween and is_instance_valid(_new_tween):
		_new_tween.kill()
		_new_tween = null
	badge_new.visible = on
	badge_new.modulate.a = 1.0
	badge_new.scale = Vector2.ONE
	if not on or not is_inside_tree():
		return
	badge_new.pivot_offset = badge_new.size * 0.5
	_new_tween = create_tween().set_loops()
	_new_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_new_tween.tween_property(badge_new, "modulate:a", 0.42, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.parallel().tween_property(badge_new, "scale", Vector2(1.08, 1.08), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.tween_property(badge_new, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.parallel().tween_property(badge_new, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Cho kéo vật phẩm tiêu hao dùng được ra ô dùng nhanh (Túi đồ bật).
## Khi bật, chuột trái xử lý lúc nhả để kéo không vô tình dùng luôn vật phẩm.
var drag_enabled := false

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
		return
	var on_release := drag_enabled and mb.button_index == MOUSE_BUTTON_LEFT and _is_draggable()
	if mb.pressed != on_release:
		clicked.emit(self, mb.button_index)
		accept_event()

func _is_draggable() -> bool:
	return not item.is_empty() and ItemUse.can_use(StringName(String(item.get("id", ""))))

func _get_drag_data(_at: Vector2) -> Variant:
	if not drag_enabled or not _is_draggable():
		return null
	var p := TextureRect.new()
	p.texture = icon.texture
	p.texture_filter = icon.texture_filter
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.size = Vector2(72, 72) * get_global_transform_with_canvas().get_scale()
	p.modulate.a = 0.85
	set_drag_preview(p)
	return {"item_id": String(item.get("id", ""))}
