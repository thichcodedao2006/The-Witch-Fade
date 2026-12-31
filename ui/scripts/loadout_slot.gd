## Một ô trên "Thanh kỹ năng" của trang Kỹ năng: nhận kỹ năng kéo thả từ cây.
## Chuột phải: gỡ khỏi ô. Có thể kéo từ ô này sang ô khác để đổi chỗ.
extends Control
class_name TWFLoadoutSlot

signal skill_dropped(slot_index: int, skill_id: StringName)
signal clear_requested(slot_index: int)
signal hovered(slot: TWFLoadoutSlot, on: bool)

@export var slot_index := 0
## Ô tuyệt kỹ: chỉ nhận skill loại Tối thượng.
@export var ult_only := false
## Input action để hiện chữ phím (skill_1…skill_4).
@export var key_action: StringName = &"skill_1"

@onready var icon: TextureRect = $Clip/Icon
@onready var drop_fx: Control = $Drop
@onready var dot: TextureRect = $Dot
@onready var key_label: Label = $Key/Label
@onready var name_label: Label = $Name

var skill_id: StringName = &""

func _ready() -> void:
	drop_fx.visible = false
	refresh_key_label()
	TWFSettings.add_keybind_listener(refresh_key_label)
	mouse_entered.connect(func(): hovered.emit(self, true))
	mouse_exited.connect(func(): drop_fx.visible = skill_id == &"" and not ult_only; hovered.emit(self, false))
	set_skill(null)

func refresh_key_label() -> void:
	if not is_node_ready():
		return
	(key_label.get_parent() as CanvasItem).visible = not TWFTouch.is_active()
	var k := TWFSkillSlot.key_label(key_action)
	if k != "":
		key_label.text = k

func set_skill(data: SkillData) -> void:
	skill_id = data.id if data else &""
	icon.texture = TWFSkillIcons.get_icon(data)
	icon.visible = data != null
	dot.visible = data != null
	if data:
		dot.texture = load("res://assets/ui/Man_04_KyNang/04_ThanhKyNang/Elem_Dot_%s.png" % _elem_key(data.element))
	name_label.text = data.display_name if data else ("Tối thượng" if ult_only else "Trống")
	name_label.theme_type_variation = &"InkBodyBold" if data else &"InkItalicFaded"
	drop_fx.visible = data == null and not ult_only

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and data.has("skill_id") and bool(data.get("ult", false)) == ult_only
	drop_fx.visible = ok or (skill_id == &"" and not ult_only)
	return ok

func _drop_data(_at: Vector2, data: Variant) -> void:
	drop_fx.visible = false
	skill_dropped.emit(slot_index, StringName(data.skill_id))

func _get_drag_data(_at: Vector2) -> Variant:
	if skill_id == &"":
		return null
	var p := TextureRect.new()
	p.texture = icon.texture
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.size = Vector2(72, 72) * get_global_transform().get_scale()
	set_drag_preview(p)
	return {"skill_id": skill_id, "ult": ult_only, "from_slot": slot_index}

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and skill_id != &"":
		clear_requested.emit(slot_index)
		accept_event()

static func _elem_key(e: Constants.Element) -> String:
	match e:
		Constants.Element.KIM: return "kim"
		Constants.Element.MOC: return "moc"
		Constants.Element.THUY: return "thuy"
		Constants.Element.HOA: return "hoa"
		Constants.Element.THO: return "tho"
	return "moc"
