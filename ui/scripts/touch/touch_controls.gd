class_name TWFTouchControls
extends Control
## Lớp điều khiển cảm ứng của HUD: chia từng ngón tay cho cần di chuyển, nút chiêu và các khối HUD
## chạm được, rồi đổi thành action trong Input Map. Gameplay không biết đang chơi bằng gì.
##
## Vì sao không dùng nút thường: Godot chỉ giả lập chuột cho MỘT ngón, mà game cần vừa đi vừa đánh.
## Lúc đang chơi, giả lập chuột bị tắt (chạm màn hình không thành đòn đánh thường);
## mở bảng, hội thoại, hướng dẫn… thì bật lại để các nút sẵn có bấm được như chuột.

const MOVE_ACTIONS := {&"left": Vector2.LEFT, &"right": Vector2.RIGHT, &"up": Vector2.UP, &"down": Vector2.DOWN}
const SPRINT := &"sprint"
const DASH := &"dash"
const QUEST_PAGE := "Nhiệm vụ"

@export var hud: TWFHud
@export var binder: HudBinder
@export var game_settings: TWFGameSettings
@export var wheel: TWFElementWheel

@export_group("Cảm giác chạm")
## Kéo nút chiêu quá mức này (px khung thiết kế) mới tính là ngắm tay.
@export var aim_threshold := 30.0
## Giữ cầu đổi hệ chừng này giây thì mở vòng Ngũ hành.
@export var wheel_hold_time := 0.35
## Mỗi lần bấm + / − trên bản đồ lớn.
@export var map_zoom_step := 1.4

@onready var layout: TWFTouchHudLayout = $HudLayout
@onready var aim: TWFTouchAim = $Aim
@onready var play: Control = $Play
@onready var joystick: TWFTouchJoystick = $Play/Joystick
@onready var attack: TWFTouchButton = $Play/Attack
@onready var attack_orb: TWFElementOrb = $Play/Attack/Orb
@onready var skill_buttons: Array[TWFTouchSkillButton] = [$Play/Skill1, $Play/Skill2, $Play/Skill3, $Play/Skill4]
@onready var dash: TWFTouchButton = $Play/Dash
@onready var swap: TWFTouchButton = $Play/Swap
@onready var swap_orb: TWFElementOrb = $Play/Swap/Orb
@onready var settings_button: TWFTouchButton = $Play/Settings
@onready var cancel_zone: TWFTouchCancelZone = $Play/CancelZone
@onready var menu: Control = $Menu
@onready var close_button: Button = $Menu/Close
@onready var zoom_in: Button = $Menu/ZoomIn
@onready var zoom_out: Button = $Menu/ZoomOut

var _caster: SkillCaster
var _playing := false                # người chơi đang điều khiển nhân vật (không bảng nào che)
var _fishing := false
var _fingers := {}                   # mọi ngón đang chạm màn hình
var _owners := {}                    # ngón -> TWFTouchButton đang giữ
var _aiming_ui := false
var _swap_held := -1.0               # đã giữ cầu đổi hệ bao lâu; < 0: không giữ

func _ready() -> void:
	if hud == null or binder == null or game_settings == null or wheel == null:
		push_error("TWFTouchControls: chưa gán đủ hud, binder, game_settings, wheel trong hud.tscn")
		set_process(false)
		set_process_input(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_connect_buttons()
	EventBus.fishing_state_changed.connect(_on_fishing_state_changed)
	EventBus.flag_changed.connect(_on_flag_changed)
	get_viewport().size_changed.connect(_fit)
	TWFTouch.add_listener(_on_mode_changed)
	_fit()
	_on_mode_changed.call_deferred()             # đợi HUD (node cha) sẵn sàng

func _exit_tree() -> void:
	TWFTouch.remove_listener(_on_mode_changed)
	_release_all()
	Input.emulate_mouse_from_touch = true

func _notification(what: int) -> void:
	# Rời ứng dụng giữa lúc đang giữ nút: hệ điều hành không báo nhả tay.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_fingers.clear()
		if is_node_ready():
			_release_all()

func _fit() -> void:
	TWFUI.fit_control(self, TWFUI.screen_size(self))

func _connect_buttons() -> void:
	joystick.moved.connect(_on_moved)
	attack.touch_started.connect(func() -> void: _press_action(_caster.basic_action if _caster else &"attack"))
	attack.touch_ended.connect(func() -> void: _release_action(_caster.basic_action if _caster else &"attack"))
	dash.touch_started.connect(_press_action.bind(DASH))
	dash.touch_ended.connect(_release_action.bind(DASH))
	for i in skill_buttons.size():
		skill_buttons[i].touch_started.connect(_on_skill_started.bind(i))
		skill_buttons[i].touch_dragged.connect(_on_skill_dragged.bind(i))
		skill_buttons[i].touch_ended.connect(_on_skill_ended.bind(i))
	swap.touch_started.connect(func() -> void: _swap_held = 0.0)
	swap.touch_ended.connect(_on_swap_ended)
	settings_button.touch_started.connect(func() -> void: game_settings.request_open())
	close_button.pressed.connect(_on_close_pressed)
	zoom_in.pressed.connect(func() -> void: hud.world_map.zoom_by(map_zoom_step))
	zoom_out.pressed.connect(func() -> void: hud.world_map.zoom_by(1.0 / map_zoom_step))

# =================== Chế độ ===================

func _on_mode_changed() -> void:
	var on := TWFTouch.is_active()
	visible = on
	layout.apply(hud.get_node(^"Root") as Control, on)
	wheel.orb_override = attack_orb if on else null
	if not on:
		_set_playing(false)
		hud.quick_items.visible = true
		Input.emulate_mouse_from_touch = true

func _process(delta: float) -> void:
	if not TWFTouch.is_active():
		return
	_sync_caster()
	_set_playing(binder.can_play() and game_settings.can_open() and not _fishing)
	# Đang chơi thì chạm không được thành chuột. Chỉ tắt khi không còn ngón nào trên màn hình:
	# tắt giữa chừng thì Godot không báo nhả chuột nữa, đòn đánh thường sẽ bị giữ mãi.
	if not _playing:
		Input.emulate_mouse_from_touch = true
	elif _fingers.is_empty():
		Input.emulate_mouse_from_touch = false
	var tutorial := TutorialOverlay.active != null and not hud.book.visible
	play.visible = (_playing or tutorial) and not hud.is_user_hud_hidden()
	hud.quick_items.visible = not DialogManager.is_running()      # khung thoại nằm đè lên hai ô này
	_update_menu()
	_update_aiming()
	if _swap_held >= 0.0 and _swap_held < wheel_hold_time:
		_swap_held += delta
		if _swap_held >= wheel_hold_time:
			wheel.open()

func _set_playing(on: bool) -> void:
	if on == _playing:
		return
	_playing = on
	aim.enabled = on
	if on:
		# Ngón vừa bấm đóng bảng còn đang giữ "chuột": đừng để nó thành một đòn đánh.
		if _caster and not _fingers.is_empty():
			Input.action_release(_caster.basic_action)
	else:
		_release_all()
		wheel.close()                        # vừa mở bảng khác: đừng để vòng đè lên bảng đó

func _update_menu() -> void:
	var map_open := hud.world_map != null and hud.world_map.visible
	zoom_in.visible = map_open
	zoom_out.visible = map_open
	close_button.visible = TutorialOverlay.active == null \
		and (map_open or hud.book.visible or game_settings.visible or _fishing_accepts_input())

func _on_close_pressed() -> void:
	if hud.world_map and hud.world_map.visible:
		hud.world_map.close()
	elif game_settings.visible:
		game_settings.close()
	elif hud.book.visible:
		hud.book.close()
	else:
		_tap_action(&"ui_cancel")

# =================== Kỹ năng ===================

func _sync_caster() -> void:
	var c := hud.skills.caster
	if not is_instance_valid(c):
		c = null
	if c == _caster and (c == null or is_instance_valid(_caster)):
		return
	if is_instance_valid(_caster) and _caster.loadout_changed.is_connected(_refresh_skills):
		_caster.loadout_changed.disconnect(_refresh_skills)
	_caster = c
	aim.caster = c
	if c:
		c.loadout_changed.connect(_refresh_skills)
	_refresh_skills()

func _refresh_skills() -> void:
	var entries: Array[SkillInstance] = []
	if _caster:
		entries = _caster.equipped
	for i in skill_buttons.size():
		var inst: SkillInstance = entries[i] if i < entries.size() else null
		skill_buttons[i].bind(_caster, inst.data if inst else null)
	if _caster == null:
		return
	attack_orb.bind(_caster, _caster.basic.data if _caster.basic else null)
	var next := wheel.next_basic(_caster)
	swap.visible = next != null
	swap_orb.bind(_caster, next)

## Mở thêm hệ mới: cầu đổi hệ có thể vừa có hệ để đổi.
func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag.begins_with("skilltree.element."):
		_refresh_skills()

func _on_skill_started(index: int) -> void:
	if _caster:
		_press_action(_caster.slot_actions[index])

func _on_skill_dragged(offset: Vector2, index: int) -> void:
	if not _is_aiming_with(index):
		return
	if offset.length() < aim_threshold:
		return
	var button := skill_buttons[index]
	button.aim_offset = offset
	aim.set_manual(offset / button.drag_radius)

func _on_skill_ended(index: int) -> void:
	if _caster == null or not is_instance_valid(_caster):
		return
	# Bị ngắt giữa chừng (mở bảng, vào thoại) thì bỏ chiêu, không phóng.
	if not _playing or cancel_zone.hot:
		_caster.cancel_aim()
	_release_action(_caster.slot_actions[index])
	skill_buttons[index].aim_offset = Vector2.INF
	aim.release_manual()
	cancel_zone.hot = false

func _is_aiming_with(index: int) -> bool:
	return _caster != null and is_instance_valid(_caster) and _caster.is_aiming() \
		and _caster.get_aiming_skill() == skill_buttons[index].data

## Đang ngắm: dọn bớt HUD phía trên, hiện vòng hủy.
func _update_aiming() -> void:
	var aiming := false
	for i in skill_buttons.size():
		if skill_buttons[i].is_held and _is_aiming_with(i):
			aiming = true
		elif skill_buttons[i].aim_offset != Vector2.INF:
			skill_buttons[i].aim_offset = Vector2.INF        # chiêu tự phóng (tụ đủ lực) khi còn giữ
	if aiming == _aiming_ui:
		return
	_aiming_ui = aiming
	cancel_zone.visible = aiming
	settings_button.visible = not aiming
	hud.set_top_blocks_dimmed(aiming)

func _on_swap_ended() -> void:
	if _swap_held >= 0.0 and _swap_held < wheel_hold_time and _playing:
		wheel.cycle_next(_caster)
	_swap_held = -1.0

# =================== Chia ngón tay ===================

func _input(event: InputEvent) -> void:
	TWFTouch.observe(event)
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed:
			_fingers[touch.index] = true
			_on_finger_down(touch.index, touch.position)
		else:
			_fingers.erase(touch.index)
			_on_finger_up(touch.index)
		return
	var drag := event as InputEventScreenDrag
	if drag and _owners.has(drag.index):
		var button: TWFTouchButton = _owners[drag.index]
		if button is TWFTouchSkillButton:
			cancel_zone.hot = _aiming_ui and cancel_zone.hit_test(drag.position)
		button.drag(drag.position)
		get_viewport().set_input_as_handled()

func _on_finger_down(index: int, pos: Vector2) -> void:
	if _fishing_accepts_input():
		if not _contains(close_button, pos):
			_tap_action(&"interact")
		return
	if not _playing:
		return
	get_viewport().set_input_as_handled()
	if wheel.tap(pos):
		return
	for button: TWFTouchButton in _all_buttons():
		if not button.is_held and button.hit_test(pos):
			if _close_wheel(button) and button == swap:
				return                       # chạm lại cầu nhỏ chỉ để đóng vòng, không đổi hệ
			_owners[index] = button
			button.press(pos)
			return
	_close_wheel(null)
	_tap_hud(pos)

## Vòng Ngũ hành đang mở mà chạm ra ngoài thì đóng, trừ cần di chuyển và nút né: vẫn chạy né được.
## Trả về true nếu vừa đóng vòng.
func _close_wheel(button: TWFTouchButton) -> bool:
	if not wheel.is_open or button == joystick or button == dash:
		return false
	wheel.close()
	return true

func _on_finger_up(index: int) -> void:
	if not _owners.has(index):
		return
	var button: TWFTouchButton = _owners[index]
	_owners.erase(index)
	button.release()
	get_viewport().set_input_as_handled()

func _release_all() -> void:
	for button: TWFTouchButton in _owners.values():
		button.release()
	_owners.clear()

func _all_buttons() -> Array[TWFTouchButton]:
	var out: Array[TWFTouchButton] = [joystick, attack, dash, swap, settings_button]
	out.append_array(skill_buttons)
	return out

## Các khối HUD chạm được. Chuột giả lập đang tắt nên chúng không tự nhận chạm.
func _tap_hud(pos: Vector2) -> void:
	if _contains(hud.prompt, pos):
		_tap_action(&"interact")
		return
	for slot in hud.quick_slots:
		if slot and _contains(slot, pos):
			slot.use_requested.emit(slot.slot_index)
			return
	if _contains(hud.book_button, pos):
		hud.book_button.pressed.emit()
	elif hud.world_map and _contains(hud.minimap, pos):
		hud.world_map.toggle()
	elif _contains(hud.tracker, pos):
		hud.book.toggle(QUEST_PAGE)

func _contains(c: Control, pos: Vector2) -> bool:
	if c == null or not c.is_visible_in_tree() or c.modulate.a < 0.5:
		return false
	return Rect2(Vector2.ZERO, c.size).has_point(c.get_global_transform_with_canvas().affine_inverse() * pos)

# =================== Câu cá ===================

func _on_fishing_state_changed(state: StringName, _payload: Dictionary) -> void:
	_fishing = state != &"closed"

func _fishing_accepts_input() -> bool:
	return _fishing and not DialogManager.is_running() and not get_tree().paused

# =================== Input Map ===================

func _on_moved(direction: Vector2, running: bool) -> void:
	for action: StringName in MOVE_ACTIONS:
		var strength := maxf(0.0, direction.dot(MOVE_ACTIONS[action]))
		if strength > 0.0:
			Input.action_press(action, strength)
		else:
			_release_action(action)
	if running and not Input.is_action_pressed(SPRINT):
		Input.action_press(SPRINT)
	elif not running:
		_release_action(SPRINT)

func _press_action(action: StringName) -> void:
	Input.action_press(action)

func _release_action(action: StringName) -> void:
	if Input.is_action_pressed(action):
		Input.action_release(action)

## Bấm rồi nhả ngay, đi qua hàng đợi sự kiện: cho action được đọc bằng _unhandled_input.
func _tap_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)
