@tool
## Một ô kỹ năng: khung theo trạng thái, icon, lớp hồi chiêu dạng quạt, phím, chi phí mana.
## Hai chế độ:
##   - Có caster (trong game): icon, mana, hồi chiêu đều đọc từ SkillCaster mỗi frame.
##   - Không caster (xem thử trong editor): dùng các @export và start_cooldown().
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

## Nguồn dữ liệu khi chạy game. Null = chế độ xem thử.
var caster: SkillCaster
var data: SkillData

var _cd_left := 0.0
var _cd_total := 0.0
var _state: State = State.READY

func _ready() -> void:
	cd_bar.visible = false
	cd_label.visible = false
	_apply()

## Nối ô vào một skill thật. p_data = null nghĩa là ô trống.
func bind(p_caster: SkillCaster, p_data: SkillData, action: StringName) -> void:
	caster = p_caster
	data = p_data
	if p_data:
		# set_state() lấy icon từ hai biến này, nên phải gán cả hai —
		# gán thẳng icon.texture sẽ bị ghi đè ngay lần đổi trạng thái kế tiếp.
		icon_ready = p_data.icon
		icon_nomana = p_data.icon
		tooltip_text = p_data.display_name
	# Ô đánh thường dùng icon chuột, không ghi đè bằng chữ.
	if key_icon == null and action != &"":
		key_text = key_label(action)
	cost_text = _cost_label()
	modulate.a = 1.0 if p_data else 0.35
	_state = State.READY
	_apply()

func _apply() -> void:
	$Key/Label.text = key_text
	$Key/Icon.texture = key_icon
	$Key/Icon.visible = key_icon != null
	$Cost.text = cost_text
	set_state(start_state if caster == null else _state)

func set_state(s: State) -> void:
	_state = s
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
	if frame.texture:
		frame.size = frame.texture.get_size()
		frame.position = (Vector2(size.x, size.x) - frame.size) * 0.5

## Chỉ dùng ở chế độ xem thử. Trong game hồi chiêu đọc thẳng từ SkillCaster.
func start_cooldown(seconds: float) -> void:
	_cd_total = seconds
	_cd_left = seconds
	cd_bar.visible = true
	cd_label.visible = true

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if caster != null and data != null:
		_sync()
		return
	if _cd_left <= 0.0:
		return
	_cd_left = max(0.0, _cd_left - delta)
	cd_bar.value = _cd_left / _cd_total * 100.0
	cd_label.text = _time_label(_cd_left)
	if _cd_left <= 0.0:
		cd_bar.visible = false
		cd_label.visible = false

## Đọc trạng thái thật từ SkillCaster, không giữ bản sao nào.
func _sync() -> void:
	var left := caster.get_cooldown_left(data)
	var cooling := left > 0.0
	cd_bar.visible = cooling
	cd_label.visible = cooling
	if cooling:
		cd_bar.value = caster.get_cooldown_ratio(data) * 100.0
		cd_label.text = _time_label(left)

	var want := State.READY
	if caster.is_aiming() and caster.get_aiming_skill() == data:
		want = State.ACTIVE
	elif not caster.can_afford(data):
		want = State.NO_MANA
	if want != _state:
		set_state(want)          # chỉ gọi khi đổi: set_state() có gán texture

func _time_label(seconds: float) -> String:
	return ("%.1f" % seconds) if seconds < 10.0 else str(ceili(seconds))

func _cost_label() -> String:
	if data == null or caster == null:
		return ""
	var cost := data.get_mana_cost(caster.get_level(data))
	return "" if cost <= 0.0 else str(int(round(cost)))

## Chữ ngắn cho phím của một input action. Ưu tiên chuột: "LMB", "RMB".
static func key_label(action: StringName) -> String:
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
