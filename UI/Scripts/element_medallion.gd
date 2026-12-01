## Huy hiệu một hệ trên vòng Ngũ hành. Bấm để chọn hệ; hệ bị khoá có thể giữ chuột để mở
## (chỉ khi binder cho phép – can_unlock).
extends Control
class_name TWFElementMedallion

signal selected(element: String)
signal unlock_requested(element: String)

enum State { LOCKED, UNLOCKED, SELECTED }

@export var element := "moc"
@export var tex_unlocked: Texture2D
@export var tex_selected: Texture2D
@export var tex_locked: Texture2D
@export var hold_time := 1.5

@onready var art: TextureRect = $Art
@onready var vfx: TWFUnlockVFX = $VFX
@onready var hover_fx: Control = $Hover

var state: State = State.LOCKED
var can_unlock := false
var _holding := false
var _t := 0.0

func _ready() -> void:
	(hover_fx as TextureRect).texture = tex_selected
	hover_fx.visible = false
	mouse_entered.connect(func(): hover_fx.visible = state != State.SELECTED)
	mouse_exited.connect(func(): hover_fx.visible = false; _stop())
	set_state(state)

func set_state(s: State) -> void:
	state = s
	if not is_node_ready():
		return
	art.texture = {State.LOCKED: tex_locked, State.UNLOCKED: tex_unlocked, State.SELECTED: tex_selected}[s]

func play_unlock() -> void:
	vfx.play_burst()

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		if state == State.LOCKED:
			if can_unlock:
				_holding = true
				_t = 0.0
		else:
			selected.emit(element)
		accept_event()
	else:
		_stop()

func _stop() -> void:
	if _holding:
		_holding = false
		vfx.cancel()

func _process(delta: float) -> void:
	if not _holding:
		return
	_t += delta
	vfx.set_hold(_t / hold_time)
	if _t >= hold_time:
		_holding = false
		unlock_requested.emit(element)
