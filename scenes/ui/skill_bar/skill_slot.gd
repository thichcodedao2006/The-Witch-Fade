class_name SkillSlot
extends Control

## Một ô trên thanh skill: icon, phím, vòng hồi chiêu + số giây, nhãn Lv2,
## tô xám khi thiếu Mana, chớp sáng khi hồi xong. Chỉ ĐỌC từ SkillCaster, không tự thi triển.

@export var border_color := Color("#7ED63A")           # grass-main (Bảng màu hệ Cỏ)
@export var ultimate_border_color := Color("#FFE45C")  # accent-sun
@export var no_mana_tint := Color(0.35, 0.4, 0.45)
@export var fail_tint := Color(1.0, 0.35, 0.35)
## Độ sáng viền khi đang giữ phím nhắm skill này.
@export var aiming_highlight := Color(1.7, 1.7, 1.7)
## Hồi chiêu ngắn hơn mức này (đòn nền) thì không hiện số giây.
@export var min_cooldown_to_show_time := 1.0

@onready var _frame: Panel = $Frame
@onready var _icon: TextureRect = $Icon
@onready var _cooldown: TextureProgressBar = $Cooldown
@onready var _time: Label = $Time
@onready var _key: Label = $Key
@onready var _level: Label = $Level

var data: SkillData
var caster: SkillCaster
var _was_cooling := false

func setup(p_caster: SkillCaster, p_data: SkillData, action: StringName, is_ultimate := false) -> void:
	caster = p_caster
	data = p_data
	_icon.texture = data.icon if data else null
	_key.text = action_label(action)
	tooltip_text = data.display_name if data else ""
	var style := (_frame.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = ultimate_border_color if is_ultimate else border_color
	_frame.add_theme_stylebox_override(&"panel", style)
	_cooldown.value = 0.0
	_time.text = ""
	_level.visible = false
	modulate.a = 1.0 if data else 0.4
	if caster:
		caster.skill_cast.connect(_on_skill_cast)
		caster.cast_failed.connect(_on_cast_failed)
		caster.aim_started.connect(_on_aim_started)
		caster.aim_ended.connect(_on_aim_ended)

func _process(_delta: float) -> void:
	if data == null or caster == null:
		return
	var left := caster.get_cooldown_left(data)
	_cooldown.value = caster.get_cooldown_ratio(data)
	var cooling := left > 0.0
	var long_cd := data.get_cooldown(caster.get_level(data)) >= min_cooldown_to_show_time
	if cooling and long_cd:
		_time.text = "%d" % ceili(left) if left >= 1.0 else "%.1f" % left
	else:
		_time.text = ""
	if _was_cooling and not cooling and long_cd:
		_flash(Color(1.8, 1.8, 1.8))
	_was_cooling = cooling

	_icon.modulate = Color.WHITE if caster.can_afford(data) else no_mana_tint
	# Tối thượng luôn Lv2 nên không cần nhãn.
	_level.visible = data.max_level > data.min_level and caster.get_level(data) >= 2

func _on_skill_cast(cast_data: SkillData, _level_cast: int) -> void:
	if cast_data != data:
		return
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.88, 0.88), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.1)

func _on_aim_started(aim_data: SkillData) -> void:
	if aim_data == data:
		_frame.self_modulate = aiming_highlight
		pivot_offset = size * 0.5
		scale = Vector2(1.1, 1.1)

func _on_aim_ended(aim_data: SkillData, _casted: bool) -> void:
	if aim_data == data:
		_frame.self_modulate = Color.WHITE
		scale = Vector2.ONE

func _on_cast_failed(fail_data: SkillData, reason: StringName) -> void:
	if fail_data == data and reason == &"mana":
		_flash(fail_tint)

func _flash(color: Color) -> void:
	var tw := create_tween()
	tw.tween_property(self, "self_modulate", Color.WHITE, 0.25).from(color)

## Chữ ngắn cho phím của một input action. Ưu tiên chuột: "LMB", "RMB".
static func action_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	for ev in events:
		var mb := ev as InputEventMouseButton
		if mb:
			match mb.button_index:
				MOUSE_BUTTON_LEFT: return "LMB"
				MOUSE_BUTTON_RIGHT: return "RMB"
				MOUSE_BUTTON_MIDDLE: return "MMB"
	for ev in events:
		var k := ev as InputEventKey
		if k:
			var code := k.keycode
			if k.physical_keycode != KEY_NONE:
				code = DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
			return OS.get_keycode_string(code)
	return ""
