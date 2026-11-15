@tool
## Một ô kỹ năng: khung theo trạng thái, icon, lớp hồi chiêu dạng quạt, phím, chi phí mana.
extends Control
class_name TWFSkillSlot

enum State { READY, ACTIVE, NO_MANA }
@export var frame_ready: Texture2D
@export var frame_active: Texture2D
@export var frame_nomana: Texture2D
@export var icon_ready: Texture2D
@export var icon_nomana: Texture2D
@export var key_text := "1":
	set(v):
		key_text = v
		if is_node_ready(): _apply()
@export var key_icon: Texture2D   ## dùng thay chữ (vd icon chuột trái)
@export var cost_text := "":
	set(v):
		cost_text = v
		if is_node_ready(): _apply()
@export var start_state: State = State.READY

@onready var frame: TextureRect = $Frame
@onready var icon: TextureRect = $Icon
@onready var cd_bar: TextureProgressBar = $Cooldown
@onready var cd_label: Label = $CooldownLabel
var _cd_left := 0.0
var _cd_total := 0.0

func _ready() -> void:
	cd_bar.visible = false
	cd_label.visible = false
	_apply()

func _apply() -> void:
	$Key/Label.text = key_text
	$Key/Icon.texture = key_icon
	$Key/Icon.visible = key_icon != null
	$Cost.text = cost_text
	set_state(start_state)

func set_state(s: State) -> void:
	match s:
		State.READY:
			frame.texture = frame_ready
			if icon_ready: icon.texture = icon_ready
		State.ACTIVE:
			frame.texture = frame_active if frame_active else frame_ready
		State.NO_MANA:
			frame.texture = frame_nomana if frame_nomana else frame_ready
			if icon_nomana: icon.texture = icon_nomana
	icon.modulate = Color(0.45, 0.52, 0.68) if s == State.NO_MANA else Color.WHITE
	# khung Active có lề sáng lớn hơn -> căn tâm lại
	frame.size = frame.texture.get_size()
	frame.position = (Vector2(size.x, size.x) - frame.size) * 0.5   # căn trong vùng ô vuông phía trên

func start_cooldown(seconds: float) -> void:
	_cd_total = seconds
	_cd_left = seconds
	cd_bar.visible = true
	cd_label.visible = true

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _cd_left <= 0.0: return
	_cd_left = max(0.0, _cd_left - delta)
	cd_bar.value = _cd_left / _cd_total * 100.0
	cd_label.text = ("%.1f" % _cd_left) if _cd_left < 10.0 else str(ceili(_cd_left))
	if _cd_left <= 0.0:
		cd_bar.visible = false
		cd_label.visible = false
