@tool
## Ô tuyệt kỹ: vòng tích luỹ (0–100) và trạng thái đầy phát sáng.
extends Control
class_name TWFUltSlot

@export var frame_charging: Texture2D
@export var frame_full: Texture2D
@onready var frame: TextureRect = $Frame
@onready var ring: TextureProgressBar = $ChargeRing
@export var start_charge := 55.0

var caster: SkillCaster
var data: SkillData
var _charge := -1.0

func _ready() -> void:
	set_charge(start_charge)

## Nối ô tuyệt kỹ với skill đang gắn ở ô 4.
func bind(p_caster: SkillCaster, p_data: SkillData, action: StringName) -> void:
	caster = p_caster
	data = p_data
	var slot_icon := get_node_or_null("Icon") as TextureRect
	if slot_icon and p_data and p_data.icon:
		slot_icon.texture = p_data.icon
	var key := get_node_or_null("Key/Label") as Label
	if key and action != &"":
		key.text = TWFSkillSlot.key_label(action)
	modulate.a = 1.0 if p_data else 0.35

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or caster == null or data == null:
		return
	# Game chưa có cơ chế tích tuyệt kỹ riêng, nên vòng ngoài hiển thị tiến độ hồi chiêu.
	set_charge((1.0 - caster.get_cooldown_ratio(data)) * 100.0)

func set_charge(percent: float) -> void:
	if is_equal_approx(percent, _charge):
		return                      # tránh gán texture + tính lại size mỗi frame
	_charge = percent
	ring.value = percent
	frame.texture = frame_full if percent >= 100.0 else frame_charging
	if frame.texture:
		frame.size = frame.texture.get_size()
		frame.position = (Vector2(size.x, size.x) - frame.size) * 0.5
