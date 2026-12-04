## Một nút trên cây kỹ năng. Cấu hình trong scene (Inspector):
##   kind, skill_id, power_tier, required_points, requires (node_id các nút cha).
## Giữ chuột trái lên nút "có thể mở" ~1 giây để mở khoá (hiệu ứng TWFUnlockVFX).
## Nút skill đã học có thể kéo thả vào thanh kỹ năng.
extends Control
class_name TWFSkillNode

signal unlock_requested(node: TWFSkillNode)
signal hovered(node: TWFSkillNode, on: bool)

enum Kind { ROOT, UNLOCK, UPGRADE, POWER, ULT }
enum State { OWNED, AVAILABLE, LOCKED }

@export var kind: Kind = Kind.UNLOCK
@export var skill_id: StringName = &""
@export_range(0, 3) var power_tier := 0
## Số điểm đã đầu tư vào hệ này cần có (bậc 2: 1, bậc 3: 3, bậc 4: 5).
@export var required_points := 0
## node_id (tên node) các nút phải mở trước.
@export var requires: Array[StringName] = []
@export var caption := "":
	set(v):
		caption = v
		if is_node_ready(): $Caption/Label.text = v
@export var hold_time := 1.0

@onready var icon: TextureRect = $Clip/Icon
@onready var frame: TextureRect = $Frame
@onready var lock: Control = $Lock
@onready var hover_fx: Control = $Hover
@onready var vfx: TWFUnlockVFX = $VFX

## Khung bát giác (nút Sức mạnh) thay cho khung vuông.
@export var octagon := false

const DIR := "res://assets/ui/Man_04_KyNang/01_NutCay/"
var _tex := {}

var state: State = State.LOCKED
var _holding := false
var _hold_t := 0.0

func _ready() -> void:
	var shape := "Power" if octagon else "Skill"
	_tex = {
		State.OWNED: load(DIR + "Node_%s_Owned.png" % shape),
		State.AVAILABLE: load(DIR + "Node_%s_Available.png" % shape),
		State.LOCKED: load(DIR + "Node_%s_Locked.png" % shape),
	}
	$Well.texture = load(DIR + "Node_Well_%s.png" % shape)
	$Clip.texture = load(DIR + "Node_Mask_%s.png" % shape)
	$Caption/Label.text = caption
	hover_fx.visible = false
	mouse_entered.connect(func(): hover_fx.visible = true; hovered.emit(self, true))
	mouse_exited.connect(func(): hover_fx.visible = false; _stop_hold(); hovered.emit(self, false))
	set_state(state)

func node_id() -> StringName:
	return StringName(name)

func set_icon(tex: Texture2D) -> void:
	icon.texture = tex

func set_state(s: State) -> void:
	state = s
	if not is_node_ready():
		return
	if not _tex.is_empty():
		frame.texture = _tex[s]
	lock.visible = s == State.LOCKED
	icon.modulate = Color(0.35, 0.33, 0.3, 0.5) if s == State.LOCKED else Color.WHITE
	$Caption/Label.modulate = Color(1, 1, 1, 0.55) if s == State.LOCKED else Color.WHITE

## Gọi khi mở khoá thành công: phát phần bùng nổ.
func play_unlock() -> void:
	vfx.play_burst()

## Gọi khi không mở được (thiếu điểm…): huỷ hiệu ứng giữ.
func reject() -> void:
	vfx.cancel()
	var tw := create_tween()
	for dx in [6.0, -6.0, 3.0, 0.0]:
		tw.tween_property(frame, "position:x", frame.position.x + dx, 0.04)

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and state == State.AVAILABLE:
		_holding = true
		_hold_t = 0.0
		accept_event()
	elif not mb.pressed:
		_stop_hold()

func _stop_hold() -> void:
	if _holding:
		_holding = false
		vfx.cancel()

func _process(delta: float) -> void:
	if not _holding:
		return
	_hold_t += delta
	vfx.set_hold(_hold_t / hold_time)
	if _hold_t >= hold_time:
		_holding = false
		unlock_requested.emit(self)

## Kéo thả: chỉ nút mở khoá skill / tuyệt kỹ đã học.
func _get_drag_data(_at: Vector2) -> Variant:
	if _holding or state != State.OWNED or skill_id == &"" or not (kind == Kind.UNLOCK or kind == Kind.ULT or kind == Kind.ROOT):
		return null
	if kind == Kind.ROOT:
		return null           # đòn nền cố định, không gắn vào ô
	var p := TextureRect.new()
	p.texture = icon.texture
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.size = Vector2(72, 72) * get_global_transform().get_scale()
	p.modulate.a = 0.85
	set_drag_preview(p)
	return {"skill_id": skill_id, "ult": kind == Kind.ULT}
