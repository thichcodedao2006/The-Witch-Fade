class_name GrillSpot
extends Node3D

## Bếp nướng cá. Bấm F: máy quay zoom vào lửa, chọn cá, xoay gậy cho chín đều rồi nhấc.
## Cá sống chỉ bị lấy đi đúng lúc nhận món, nên bỏ ngang lúc nào cũng không mất cá.
## Giao diện (TWFGrillingUI) nghe EventBus.grill_state_changed và gửi thao tác về qua
## EventBus.grill_action_requested. Luật chín ở GrillCooking, phần nhìn ở GrillView.

enum State { IDLE, ENTERING, PICKING, COOKING, RESULT, LEAVING }

const TUTORIAL_FLAG := "grilling.tutorial_done"
const PLAYER_FADE_TIME := 0.25
## Cháy quá chừng này thì cá tự rời lửa, khỏi bắt người chơi nhìn cục than.
const GIVE_UP_SHARE := 0.9
## Kéo chuột hết chiều cao màn hình thì gậy xoay bao nhiêu rad.
const DRAG_TURN := 6.5

@export var interactable: Interactable
@export var camera: PhantomCamera3D
@export var view: GrillView

@export_group("Món")
@export var fish: Array[GrillFishData] = []
@export var burnt_id: StringName = &"ca_chay_sem"
## Tổng số cá nướng (kể cả cá cháy) được mang theo người.
@export var max_cooked := 10

@export_group("Độ khó")
## Cá Rô Suối xoay đều thì vàng đẹp ở giây thứ mấy.
@export var cook_seconds := 14.0
## Khoảng vàng rộng bao nhiêu trước khi cháy (1 = 100%). Lớn hơn thì dễ hơn.
@export var golden_width := 1.3
## Tốc độ xoay khi giữ phím (rad/giây). 3,14 = 2 giây một vòng.
@export var spin_speed := 3.14
## Cháy từ bao nhiêu phần con cá thì thành Cá Cháy Sém.
@export_range(0.05, 1.0) var burnt_share := 0.333

@export_group("Chỗ đặt")
## Tắt khi đặt chồng lên một đống lửa có sẵn: bếp chỉ hiện ra trong lúc nướng.
@export var always_visible := true
## Vật có sẵn cần ẩn trong lúc nướng (vd. đống lửa trại cũ).
@export var hide_while_grilling: Array[Node3D] = []

var _state := State.IDLE
var _player: PlayerCharacter
var _cooking: GrillCooking
var _index := 0
var _ui_turn := 0.0
var _dragging := false
var _drag := 0.0
var _hidden: Array[Node3D] = []
var _player_fade: Tween


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")            # đang nướng (unhandled_input bật) thì Esc không mở Cài đặt
	view.visible = always_visible
	interactable.interacted.connect(_on_interacted)
	set_process(false)
	set_process_unhandled_input(false)


func _exit_tree() -> void:
	if _state != State.IDLE:                     # map bị gỡ giữa lúc nướng: trả lại mọi thứ đang giữ
		CutsceneDirector.release_camera()
		_end_session()


func is_grilling() -> bool:
	return _state != State.IDLE


# ------------------ Vào và ra ------------------

func _on_interacted(by: Node3D) -> void:
	if _state != State.IDLE or not by is PlayerCharacter:
		return
	var why := _refusal()
	if not why.is_empty():
		EventBus.toast_requested.emit(why.icon, why.title, why.text, "warn")
		return
	_begin_session(by as PlayerCharacter)


func _begin_session(player: PlayerCharacter) -> void:
	_state = State.ENTERING
	_player = player
	_player.set_controls_enabled(false)
	interactable.enabled = false
	interactable.hide_interact()
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	EventBus.grill_action_requested.connect(_on_action)
	set_process(true)
	set_process_unhandled_input(true)
	_hide_surroundings()
	_fade_player(false)
	view.visible = true
	view.set_active(true)
	_index = _first_available()
	view.show_fish(fish[_index])
	EventBus.grill_state_changed.emit(&"entering", {})
	await CutsceneDirector.focus_camera(camera)
	if _state == State.ENTERING:
		_enter_picking()


func _leave() -> void:
	if _state == State.LEAVING or _state == State.IDLE:
		return
	_state = State.LEAVING
	_cooking = null
	view.set_active(false)
	EventBus.grill_state_changed.emit(&"leaving", {})
	_fade_player(true)
	await CutsceneDirector.release_camera()
	if _state == State.LEAVING:
		_end_session()


func _end_session() -> void:
	_state = State.IDLE
	_cooking = null
	_ui_turn = 0.0
	_dragging = false
	set_process(false)
	set_process_unhandled_input(false)
	if EventBus.grill_action_requested.is_connected(_on_action):
		EventBus.grill_action_requested.disconnect(_on_action)
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	view.visible = always_visible
	interactable.enabled = true
	CutsceneDirector.release_world(self)
	CutsceneDirector.unprotect_player(self)
	if is_instance_valid(_player):
		_player.visible = true
		_player.set_controls_enabled(true)
	_player = null
	EventBus.grill_state_changed.emit(&"closed", {})


# ------------------ Chọn cá ------------------

func _enter_picking() -> void:
	_state = State.PICKING
	_cooking = null
	_select(_index)


func _select(index: int) -> void:
	_index = posmod(index, fish.size())
	view.show_fish(fish[_index])
	var list: Array[Dictionary] = []
	for f in fish:
		var item := ItemDB.get_item(f.raw_id)
		list.append({
			"name": item.display_name if item else String(f.raw_id), "icon": item.icon if item else null,
			"hint": f.hint, "have": _have(f.raw_id), "free": _free(f),
		})
	EventBus.grill_state_changed.emit(&"picking", {"fish": list, "index": _index})


func _start_cooking() -> void:
	var why := _refusal()
	if why.is_empty() and _free(fish[_index]) <= 0:
		why = {"text": "Con này để dành cho Lão Ngư Dân" if _have(fish[_index].raw_id) > 0 else "Trong túi không có loài cá này"}
	if not why.is_empty():
		_say(why.text)
		return
	_cooking = GrillCooking.new(fish[_index], cook_seconds, golden_width, spin_speed, burnt_share)
	_ui_turn = 0.0
	_dragging = false
	_drag = 0.0
	_state = State.COOKING
	view.show_fish(fish[_index])
	view.start(_cooking)
	EventBus.grill_state_changed.emit(&"cooking", {"first": not WorldState.is_set(TUTORIAL_FLAG)})


# ------------------ Nướng ------------------

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or (_player.health and _player.health.is_dead):
		_leave()
		return
	if _state != State.COOKING:
		return
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false
	var turn := clampf(Input.get_axis(&"left", &"right") + _ui_turn, -1.0, 1.0)
	_cooking.step(delta, turn, _drag if _dragging else NAN)
	_drag = 0.0
	if _cooking.shares().z > GIVE_UP_SHARE:
		_serve(true)


func _lift() -> void:
	if _cooking.result() == GrillCooking.Result.RAW:
		view.nudge()
		_say("Còn mặt chưa chín, xoay thêm đã")
		return
	_serve(_cooking.result() == GrillCooking.Result.BURNT)


## Đổi một con cá sống lấy một món, trong cùng một bước.
func _serve(burnt: bool) -> void:
	_state = State.RESULT                        # đổi trước, bấm dồn cũng chỉ nhận một lần
	var data := fish[_index]
	var id := burnt_id if burnt else data.cooked_id
	var inv := ItemInventory.of_player(get_tree())
	if inv == null or _free(data) <= 0 or not inv.remove(data.raw_id):
		_leave()
		return
	inv.add(id)
	WorldState.set_flag(TUTORIAL_FLAG)
	view.finish(burnt)
	var item := ItemDB.get_item(id)
	var can_pick := _refusal().is_empty()
	var s := _cooking.shares()
	EventBus.grill_state_changed.emit(&"result", {
		"name": item.display_name, "icon": item.icon, "text": item.description, "burnt": burnt,
		"seconds": _cooking.time, "golden": s.y, "charred": s.z,
		"again": can_pick and _free(data) > 0, "can_pick": can_pick,
	})


# ------------------ Thao tác ------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_action(&"back", null)
	elif event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_on_action(&"confirm", null)
	elif _state == State.PICKING and event.is_action_pressed(&"left"):
		_select(_index - 1)
	elif _state == State.PICKING and event.is_action_pressed(&"right"):
		_select(_index + 1)
	elif _state == State.COOKING and event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.is_pressed()
	elif _dragging and event is InputEventMouseMotion:
		_drag += (event as InputEventMouseMotion).relative.y / get_viewport().get_visible_rect().size.y * DRAG_TURN


func _on_action(action: StringName, value: Variant) -> void:
	match action:
		&"select":
			if _state == State.PICKING:
				_select(int(value))
		&"turn":
			_ui_turn = float(value)
		&"confirm":
			match _state:
				State.PICKING:
					_start_cooking()
				State.RESULT:
					_after_result()
				State.COOKING:
					_lift()
		&"back":
			match _state:
				State.PICKING:
					_leave()
				State.COOKING, State.RESULT:
					if _refusal().is_empty():
						_enter_picking()
					else:
						_leave()


## F ở màn kết quả: nướng tiếp cùng loài, hết loài đó thì chọn lại, không nướng được nữa thì rời bếp.
func _after_result() -> void:
	if not _refusal().is_empty():
		_leave()
	elif _free(fish[_index]) > 0:
		_start_cooking()
	else:
		_index = _first_available()
		_enter_picking()


func _say(text: String) -> void:
	EventBus.grill_state_changed.emit(&"message", {"text": text})


# ------------------ Túi đồ ------------------

func _have(id: StringName) -> int:
	var inv := ItemInventory.of_player(get_tree())
	return inv.amount(id) if inv else 0


## Số cá nướng được sau khi chừa phần các nhiệm vụ đang làm còn cần.
func _free(data: GrillFishData) -> int:
	var reserved := 0
	for quest in QuestManager.get_active():
		for goal in quest.objectives:
			var collect := goal as CollectObjective
			if collect and collect.item_id == data.raw_id and collect.consume_on_turn_in:
				reserved += collect.required_count
	return GrillCooking.free_count(_have(data.raw_id), reserved)


func _cooked_total() -> int:
	var total := _have(burnt_id)
	for f in fish:
		total += _have(f.cooked_id)
	return total


func _first_available() -> int:
	if _free(fish[_index]) > 0:
		return _index
	for i in fish.size():
		if _free(fish[i]) > 0:
			return i
	return 0


## Vì sao lúc này không nướng thêm được con nào. Rỗng = nướng được.
func _refusal() -> Dictionary:
	var any := false
	var icon: Texture2D = null
	for f in fish:
		if _free(f) > 0:
			any = true
		if _have(f.raw_id) > 0 and icon == null:
			icon = ItemDB.get_item(f.raw_id).icon
	if _cooked_total() >= max_cooked:
		return {"icon": ItemDB.get_item(fish[0].cooked_id).icon, "title": "Đủ cá nướng rồi",
			"text": "Chỉ mang được %d con cá nướng, ăn bớt đã" % max_cooked}
	if any:
		return {}
	if icon != null:
		return {"icon": icon, "title": "Cá này có người chờ", "text": "Số cá trong túi để dành cho Lão Ngư Dân"}
	return {"icon": ItemDB.get_item(fish[0].raw_id).icon, "title": "Chưa có cá để nướng", "text": "Câu vài con ở hồ rồi quay lại bếp"}


# ------------------ Cảnh quanh bếp ------------------

func _hide_surroundings() -> void:
	_hidden.clear()
	var list: Array[Node3D] = hide_while_grilling.duplicate()
	for n in get_tree().get_nodes_in_group(&"companion"):    # cú bay sát máy quay, che mất con cá
		if n is Node3D:
			list.append(n)
	for n in list:
		if is_instance_valid(n) and n.visible:
			n.visible = false
			_hidden.append(n)


func _fade_player(to_visible: bool) -> void:
	if not is_instance_valid(_player):
		return
	if _player_fade and _player_fade.is_valid():
		_player_fade.kill()
	var sprite := _player.get_node_or_null("Sprite3D") as SpriteBase3D
	_player.visible = true
	if sprite == null:
		_player.visible = to_visible
		return
	_player_fade = create_tween()
	_player_fade.tween_property(sprite, "modulate:a", 1.0 if to_visible else 0.0, PLAYER_FADE_TIME)
	if not to_visible:
		_player_fade.tween_callback(_player.set_visible.bind(false))
