## Một ô kỹ năng trên HUD: khung đá, icon, lớp hồi chiêu dạng quạt, phím, chi phí mana.
##   - Có caster (trong game): icon, mana, hồi chiêu đều đọc từ SkillCaster mỗi frame.
##   - Không caster (xem thử): dùng các @export và start_cooldown().
extends Control
class_name TWFSkillSlot

enum State { READY, ACTIVE, NO_MANA }
@export var icon_ready: Texture2D
@export var key_text := "1":
	set(v):
		key_text = v
		if is_node_ready(): _apply()
@export var cost_text := "":
	set(v):
		cost_text = v
		if is_node_ready(): _apply()
@export var start_state: State = State.READY

@onready var icon: TextureRect = $Icon
@onready var cd_bar: TextureProgressBar = $Cooldown
@onready var cd_label: Label = $CooldownLabel
@onready var active_fx: CanvasItem = $Active
@onready var nomana_fx: CanvasItem = $NoMana
@onready var key_label_node: Label = $Key/Label
@onready var cost_label: Label = $Cost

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
	icon_ready = TWFSkillIcons.get_icon(p_data)
	tooltip_text = p_data.display_name if p_data else ""
	if action != &"":
		key_text = key_label(action)
	cost_text = _cost_label()
	icon.visible = p_data != null
	_state = State.READY
	_apply()

func _apply() -> void:
	key_label_node.text = key_text
	cost_label.text = cost_text
	icon.texture = icon_ready
	set_state(start_state if caster == null else _state)

func set_state(s: State) -> void:
	_state = s
	active_fx.visible = s == State.ACTIVE
	nomana_fx.visible = s == State.NO_MANA
	icon.modulate = Color(0.55, 0.6, 0.75) if s == State.NO_MANA else Color.WHITE

## Chỉ dùng ở chế độ xem thử. Trong game hồi chiêu đọc thẳng từ SkillCaster.
func start_cooldown(seconds: float) -> void:
	_cd_total = seconds
	_cd_left = seconds
	cd_bar.visible = true
	cd_label.visible = true

## 0–100: phần đã nạp (dùng cho ô tuyệt kỹ khi gọi tay).
func set_charge(percent: float) -> void:
	var left := clampf(100.0 - percent, 0.0, 100.0)
	cd_bar.visible = left > 0.0
	cd_bar.value = left
	cd_label.visible = false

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
		set_state(want)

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
