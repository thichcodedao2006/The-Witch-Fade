class_name Companion
extends FlyingNPC

## Thực thể giao kèo: bay theo điểm neo trên đầu Player, không bị giết,
## không thuộc group "npc" (Karma).

## Tên Marker3D trong Player làm điểm neo. Không có thì neo vào chính Player.
@export var anchor_name := "CompanionAnchor"
@export var screen_notifier: VisibleOnScreenNotifier3D
## Ra khỏi màn hình liên tục bao lâu thì dịch chuyển (giây).
@export var offscreen_grace := 0.4
## Dự phòng khi notifier không báo được (camera chưa sẵn sàng…).
@export var hard_teleport_distance := 25.0
## (Tùy chọn) hiệu ứng khói khi hiện ra, ví dụ một scene OneShotEffect.
@export var appear_effect: PackedScene

@export_group("Bay")
## Hệ số bám: lớn = sát, nhỏ = trôi/trễ hơn.
@export var smoothing := 6.0
@export var max_speed := 14.0
@export var bob_height := 0.12
@export var bob_speed := 2.5

@export_group("Đấu Boss")
## Timeline cảnh báo của cú khi bắt đầu đánh Boss rồi tạm biến mất. Để trống = ẩn luôn không thoại.
@export var boss_warning_timeline := "boss_owl_retreat"
## Thời gian hiệu ứng biến mất / hiện lại khi vào và rời trận Boss (giây).
@export var boss_vanish_duration := 0.4

enum Maneuver { NONE, ORBIT, LEAD }

var _bob_t := 0.0
var _offscreen_time := 0.0
var _owner_char: BaseCharacter
var _active_boss: Node = null
var _hidden_for_boss := false
var _boss_fx_tween: Tween
var _sprite_base_scale := Vector3.ONE
var _sprite_base_recorded := false
var _maneuver := Maneuver.NONE
var _maneuver_time := 0.0
var _maneuver_duration := 0.0
var _maneuver_center := Vector3.ZERO
var _maneuver_radius := 2.4
var _maneuver_height := 1.8
var _maneuver_start_angle := 0.0
var _maneuver_on_done: Callable = Callable()

## Luôn bám theo người chơi nên không bao giờ ngủ.
func can_sleep() -> bool:
	return false

func _ready() -> void:
	super._ready()
	add_to_group(&"companion")
	collision_layer = 0
	collision_mask = 0
	var sp := get_node_or_null("Sprite3D") as Node3D
	if sp:
		_sprite_base_scale = sp.scale
		_sprite_base_recorded = true
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player:
		_owner_char = player as BaseCharacter
				# Tìm ở mọi cấp: Marker đặt trong Direction hay ngay dưới Player đều được
		var anchor := player.find_child(anchor_name, true, false) as Node3D
		if anchor == null:
			push_warning("Companion: không tìm thấy '%s' trong Player → neo vào chân Player" % anchor_name)
		start_following(anchor if anchor else player)
		teleport_to(follow_target.global_position, false)
	# Chuyển khu: màn đang tối, đặt thẳng về điểm neo thay vì bay ngang qua map
	EventBus.area_change_finished.connect(_on_area_change_finished)
	EventBus.boss_fight_started.connect(_on_boss_fight_started)
	EventBus.boss_fight_ended.connect(_on_boss_fight_ended)
	if get_node_or_null("OwlChatter") == null:
		var chatter := OwlChatter.new()
		chatter.name = "OwlChatter"
		add_child(chatter)

func _physics_process(delta: float) -> void:
	if _hidden_for_boss:
		velocity = Vector3.ZERO
		return
	if screen_notifier and not screen_notifier.is_on_screen():
		_offscreen_time += delta
	else:
		_offscreen_time = 0.0
	super._physics_process(delta)
	_bob_t += delta

func _on_area_change_finished(_area_path: String) -> void:
	cancel_maneuver()
	if is_following() and not _hidden_for_boss:
		teleport_to(follow_target.global_position, false)

func _on_boss_fight_started(boss: Node) -> void:
	if boss == null or _active_boss == boss:
		return
	_active_boss = boss
	_handle_boss_retreat(boss)

func _on_boss_fight_ended(boss: Node) -> void:
	if boss != _active_boss:
		return
	_active_boss = null
	_return_from_boss()

func _handle_boss_retreat(boss: Node) -> void:
	# Chờ cutscene mở màn / hội thoại trước trận kết thúc hẳn rồi cú mới cảnh báo và biến mất.
	while is_inside_tree() and _active_boss == boss and (CutsceneDirector.is_playing() or DialogManager.is_running()):
		await get_tree().process_frame
	if not is_inside_tree() or _active_boss != boss:
		return

	if boss_warning_timeline != "":
		DialogManager.start(boss_warning_timeline)
		while is_inside_tree() and DialogManager.is_running():
			var ended: String = await DialogManager.dialog_ended
			if ended == boss_warning_timeline:
				break
	if not is_inside_tree() or _active_boss != boss:
		return

	_vanish_for_boss()

func _vanish_for_boss() -> void:
	if _hidden_for_boss:
		return
	cancel_maneuver()
	_hidden_for_boss = true
	velocity = Vector3.ZERO
	_kill_boss_fx_tween()
	var sp := get_node_or_null("Sprite3D") as Node3D
	if sp == null:
		visible = false
		return
	if not _sprite_base_recorded:
		_sprite_base_scale = sp.scale
		_sprite_base_recorded = true
	_spawn_fx_at(global_position)
	_boss_fx_tween = sp.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_boss_fx_tween.tween_property(
		sp, "scale",
		Vector3(_sprite_base_scale.x * 0.05, _sprite_base_scale.y * 1.6, _sprite_base_scale.z),
		boss_vanish_duration
	)
	_boss_fx_tween.tween_callback(func() -> void:
		if not is_instance_valid(self) or not _hidden_for_boss:
			return
		visible = false
		sp.scale = _sprite_base_scale
	)

func _return_from_boss() -> void:
	_kill_boss_fx_tween()
	var was_hidden := _hidden_for_boss
	_hidden_for_boss = false
	if not was_hidden and visible:
		return
	if is_following():
		teleport_to(follow_target.global_position, false)
	visible = true
	var sp := get_node_or_null("Sprite3D") as Node3D
	if sp == null:
		return
	if not _sprite_base_recorded:
		_sprite_base_scale = sp.scale
		_sprite_base_recorded = true
	_spawn_fx_at(global_position)
	sp.scale = Vector3(_sprite_base_scale.x * 0.05, _sprite_base_scale.y * 1.6, _sprite_base_scale.z)
	_boss_fx_tween = sp.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_boss_fx_tween.tween_property(sp, "scale", _sprite_base_scale, boss_vanish_duration)

func _kill_boss_fx_tween() -> void:
	if _boss_fx_tween and _boss_fx_tween.is_valid():
		_boss_fx_tween.kill()
	_boss_fx_tween = null

func _spawn_fx_at(point: Vector3) -> void:
	if appear_effect and get_parent():
		var fx := appear_effect.instantiate() as Node3D
		get_parent().add_child(fx)
		fx.global_position = point

func should_teleport(goal: Vector3) -> bool:
	return _offscreen_time >= offscreen_grace \
		or global_position.distance_to(goal) > hard_teleport_distance

func teleport_to(point: Vector3, with_effect := true) -> void:
	global_position = point
	velocity = Vector3.ZERO
	_offscreen_time = 0.0
	reset_physics_interpolation()
	if with_effect and appear_effect:
		var fx := appear_effect.instantiate() as Node3D
		get_parent().add_child(fx)
		fx.global_position = point
		
## Điểm cần tới: điểm neo + nhấp nhô.
func hover_goal() -> Vector3:
	return follow_target.global_position + Vector3.UP * sin(_bob_t * bob_speed) * bob_height

## Bay tới goal: càng xa càng nhanh, tối đa max_speed. move_and_slide() ở BaseCharacter lo phần còn lại.
func fly_toward(goal: Vector3) -> void:
	velocity = ((goal - global_position) * smoothing).limit_length(max_speed)

func flat_offset(goal: Vector3) -> float:
	return Vector2(goal.x - global_position.x, goal.z - global_position.z).length()

## Đã tới điểm neo: nhìn cùng hướng với Player (điểm neo đặt ở đâu trong Player cũng được).
func face_like_owner() -> void:
	if _owner_char:
		change_direction(_owner_char.direction)

# =================== Tương tác bay (vòng quanh / dẫn đường) ===================

func has_maneuver() -> bool:
	return _maneuver != Maneuver.NONE and not _hidden_for_boss

func cancel_maneuver() -> void:
	_maneuver = Maneuver.NONE
	_maneuver_time = 0.0
	_maneuver_duration = 0.0
	_maneuver_on_done = Callable()

## Bay một vòng tròn quanh center (vd. điểm câu cá), xong thì gọi on_done rồi quay lại bám Player.
func orbit_around(center: Vector3, radius := 2.4, duration := 2.6, height := 1.8, on_done := Callable()) -> void:
	if _hidden_for_boss:
		return
	_maneuver = Maneuver.ORBIT
	_maneuver_center = center
	_maneuver_radius = maxf(radius, 0.5)
	_maneuver_duration = maxf(duration, 0.2)
	_maneuver_height = height
	_maneuver_time = 0.0
	_maneuver_on_done = on_done
	var offset := global_position - center
	_maneuver_start_angle = atan2(offset.z, offset.x)

## Bay vượt lên phía trước Player hướng về target_world (như đang dẫn đường) trong duration giây.
func lead_toward(target_world: Vector3, ahead_distance := 4.5, duration := 3.5, height_offset := 1.8) -> void:
	if _hidden_for_boss:
		return
	_maneuver = Maneuver.LEAD
	_maneuver_center = target_world
	_maneuver_radius = maxf(ahead_distance, 1.0)
	_maneuver_duration = maxf(duration, 0.3)
	_maneuver_height = height_offset
	_maneuver_time = 0.0
	_maneuver_on_done = Callable()

## CompanionFollow / CompanionIdle gọi mỗi frame vật lý khi has_maneuver() = true.
func update_maneuver(delta: float) -> void:
	if _maneuver == Maneuver.NONE:
		return
	if _owner_char == null or not is_instance_valid(_owner_char) \
			or CutsceneDirector.is_playing() or DialogManager.is_running():
		cancel_maneuver()
		return
	_maneuver_time += delta
	if _maneuver_time >= _maneuver_duration:
		var done_cb := _maneuver_on_done
		cancel_maneuver()
		if done_cb.is_valid():
			done_cb.call()
		return
	var bob := sin(_bob_t * bob_speed) * bob_height
	var goal := global_position
	match _maneuver:
		Maneuver.ORBIT:
			var t := clampf(_maneuver_time / _maneuver_duration, 0.0, 1.0)
			var angle := _maneuver_start_angle + t * TAU
			goal = Vector3(
				_maneuver_center.x + cos(angle) * _maneuver_radius,
				_maneuver_center.y + _maneuver_height + bob,
				_maneuver_center.z + sin(angle) * _maneuver_radius
			)
		Maneuver.LEAD:
			var to_dest := _maneuver_center - _owner_char.global_position
			to_dest.y = 0.0
			var dir := to_dest.normalized() if to_dest.length_squared() > 0.01 else _owner_char.forward()
			goal = _owner_char.global_position + dir * _maneuver_radius \
				+ Vector3.UP * (_maneuver_height + bob)
	if global_position.distance_to(_owner_char.global_position) > hard_teleport_distance:
		cancel_maneuver()
		return
	fly_toward(goal)
	var move_dir := goal - global_position
	if move_dir.length_squared() > 0.04:
		face_direction(move_dir)
	else:
		face_direction(_maneuver_center - global_position)
	play(anim_walk)


## Talk / Idle gọi stop_moving() → giữ độ cao theo điểm neo.
func _keep_height() -> void:
	if is_following():
		_hover_y = follow_target.global_position.y + hover_height
	super._keep_height()
