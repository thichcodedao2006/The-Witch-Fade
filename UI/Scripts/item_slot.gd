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
		icon.texture = tex if tex else load(DIR + "03_IconTrangBi/Icon_Item_%s.png" % SLOT_FILE.get(item.get("slot", "head"), "Mu"))
	ghost.visible = empty and ghost_slot != "none" and SLOT_FILE.has(ghost_slot)
	if ghost.visible:
		ghost.texture = load(DIR + "02_OTrong/Slot_Ghost_%s.png" % SLOT_FILE[ghost_slot])
	level_box.visible = not empty and item.has("level")
	level_label.text = str(item.get("level", ""))
	badge_equipped.visible = item.get("equipped", false)
	badge_lock.visible = item.get("locked", false)
	badge_new.visible = item.get("new", false)

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
		clicked.emit(self, mb.button_index)
		accept_event()
