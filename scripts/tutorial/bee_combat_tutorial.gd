class_name BeeCombatTutorial
extends Node

## Tutorial chiến đấu đầu game, chạy sau chuỗi hướng dẫn HUD của cú (cờ tutorial.hud_intro):
##   1. Cutscene: nhân vật hỏi trước (ong còn ở xa ngoài màn hình); máy quay lia ra sau lưng con ong
##      ở khoảng cách xa, thấy con ong đang bay (animation move) tiến dần lại gần người chơi trong lúc cú giải thích.
##   2. Máy quay quay về góc chơi thường. Con ong tiếp tục bay tiến vào màn hình người chơi;
##      cú nói trong bong bóng rồi phát vòng hào quang (rung màn hình) chặn đứng con ong bằng hiệu ứng Quấn quanh.
##   3. Khóa đi / chạy / lướt. Cú hướng dẫn: nhấn Caps Lock đổi đòn đánh thường sang Hỏa
##      → bắn đòn đánh thường hệ Hỏa (có Cháy) → kích hoạt tương tác Quấn quanh + Cháy
##      → con ong chết → cú giải thích các hiệu ứng nguyên tố bổ trợ nhau.
## Xong thì bật DONE_FLAG (lưu cùng save), không chạy lại. Thoát giữa chừng thì lần sau chạy lại từ đầu.
## Đặt node này trong map (wood.tscn), gán bee_scene.

const DONE_FLAG := "tutorial.bee_combat"
## Đòn đánh thường hệ Mộc (Lá Độc). Tutorial đặt về đòn này lúc bắt đầu.
const SKILL_MOC := &"MOC-00"
const REACTION_ID := &"entangle_burn"
const ENTANGLE_STATUS: StatusData = preload("res://resources/combat/status/entangle.tres")
const MOVE_BLOCK_SOURCE := &"bee_combat_tutorial"

enum Step { WAITING, INTRO, AURA, SWITCH_HOA, SHOOT_HOA, FINISHED }

class _ActionStep extends CutsceneStep:
	var action: Callable
	func run() -> void:
		if not skipped and action.is_valid():
			action.call()

@export var enabled := true
@export var bee_scene: PackedScene
## Phải có đủ các cờ này (WorldState): xong hướng dẫn HUD và câu nhắc mở đầu của cú.
@export var require_flags: Array[String] = ["tutorial.hud_intro", "owl_chat.after_intro"]
## Điều kiện phải giữ liên tục bao lâu (giây) rồi mới bắt đầu (đủ để câu nhắc của cú đọc xong).
@export var delay := 4.2

@export_group("Con ong")
## Chỗ con ong xuất hiện ở xa phía trước người chơi (+Z).
@export var spawn_offset := Vector3(0.0, 0.0, 26.0)
## Điểm con ong bay tới ở cuối cảnh máy quay sau lưng ong (còn cách xa người chơi).
@export var cutscene_end_offset := Vector3(0.0, 0.0, 14.0)
## Điểm con ong bay vào màn hình người chơi và bị cú chặn đứng bằng Quấn quanh.
@export var stop_offset := Vector3(0.0, 0.0, 6.5)
## Độ cao bay so với chân người chơi (m).
@export var fly_height := 0.6
## Thời gian con ong bay tiến gần người chơi trong lúc máy quay đứng sau lưng nó (giây).
@export var cutscene_approach_time := 4.5
## Thời gian con ong bay nốt vào màn hình người chơi sau khi máy quay về góc thường (giây).
@export var final_approach_time := 2.2

@export_group("Máy quay sau lưng ong")
## Lùi ra sau điểm xuất phát cảnh quay của ong (m), theo hướng người chơi → con ong.
@export var cam_back := 4.5
## Độ cao so với chân người chơi (m).
@export var cam_height := 2.2
## Lệch sang bên (m) để con ong không che mất người chơi ở phía xa.
@export var cam_side := 1.4
@export var cam_fov := 42.0
## Thời gian lia vào góc máy này (giây).
@export var cam_blend_time := 0.9
## Thời gian lia về camera bám người chơi (giây).
@export var cam_return_time := 0.8
## Điểm nhìn trên người chơi (m).
@export var look_height := 1.1
@export var timeline_witch := "tutorial_bee_witch_ask"
@export var timeline_owl := "tutorial_bee_sighting"

@export_group("Vòng hào quang của cú")
@export var aura_line := "Ta sẽ dùng sức mạnh quấn quanh ngăn cản chuyển động của nó."
## Chờ sau câu trên rồi mới phát vòng (giây) — khớp nhịp con ong vừa bay vào màn hình.
@export var aura_delay := 1.4
## Tốc độ vòng lan ra (m/giây).
@export var aura_speed := 9.0
@export var aura_color := Color(0.72, 1.0, 0.82, 0.85)
@export var shake_strength := 0.25
@export var shake_time := 0.5

@export_group("Lời cú")
@export_multiline var line_switch_hoa := "Nó đã bị [hl]Quấn quanh[/hl]. Nhấn [key]Caps Lock[/key] rồi chọn hệ [hl]Hỏa[/hl] để đổi đòn đánh thường."
@export_multiline var line_shoot_hoa := "Dùng [key]Chuột trái[/key] bắn đòn hệ [hl]Hỏa[/hl] vào nó để kích hoạt tương tác với [hl]Quấn quanh[/hl]."
## Hai câu trên khi chơi bằng cảm ứng.
@export_multiline var line_switch_hoa_touch := "Nó đã bị [hl]Quấn quanh[/hl]. Chạm [key]quả cầu nhỏ[/key] dưới bản đồ để đổi đòn đánh thường sang hệ [hl]Hỏa[/hl]."
@export_multiline var line_shoot_hoa_touch := "Chạm [key]quả cầu lớn[/key] để bắn đòn hệ [hl]Hỏa[/hl] vào nó, kích hoạt tương tác với [hl]Quấn quanh[/hl]."
@export_multiline var line_outro_1 := "Thấy chưa? [hl]Quấn quanh[/hl] gặp [hl]Cháy[/hl] sẽ kích hoạt tương tác, khiến mục tiêu chịu thêm sát thương thiêu đốt."
@export_multiline var line_outro_2 := "Các hiệu ứng nguyên tố khác nhau có thể bổ trợ cho nhau như thế. Tự tìm thêm những cách kết hợp khác đi."

var _step := Step.WAITING
var _ok_time := 0.0
var _player: PlayerCharacter
var _caster: SkillCaster
var _bee: EnemyCharacter
var _bee_tween: Tween
var _pcam: PhantomCamera3D
var _prompt := ""

func _ready() -> void:
	if not enabled or WorldState.is_set(DONE_FLAG):
		queue_free()
		return
	if bee_scene == null:
		push_warning("%s: chưa gán bee_scene" % name)
		queue_free()

func _exit_tree() -> void:
	_hide_prompt()
	_lock_player_move(false)
	if is_instance_valid(_pcam):
		_pcam.queue_free()

func _process(delta: float) -> void:
	match _step:
		Step.WAITING:
			if not _ready_to_start():
				_ok_time = 0.0
				return
			_ok_time += delta
			if _ok_time >= delay:
				_start()
		Step.SWITCH_HOA, Step.SHOOT_HOA:
			if _basic_element() == Constants.Element.HOA:
				_step = Step.SHOOT_HOA
				_show_prompt(line_shoot_hoa_touch if TWFTouch.is_active() else line_shoot_hoa)
			else:
				_step = Step.SWITCH_HOA
				_show_prompt(line_switch_hoa_touch if TWFTouch.is_active() else line_switch_hoa)

func _ready_to_start() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	if GameManager.is_changing_area() or get_tree().paused:
		return false
	if CutsceneDirector.is_playing() or CutsceneDirector.is_hud_hidden():
		return false
	if DialogManager.is_running() or TutorialOverlay.active != null:
		return false
	return get_tree().get_first_node_in_group(Constants.Groups.PLAYER) is PlayerCharacter

# ---------------------------------------------------------------- 1–2. Cutscene + con ong bay từ xa lại gần

func _start() -> void:
	_step = Step.INTRO
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	_caster = _player.get_node_or_null("SkillCaster") as SkillCaster
	if _caster:
		_caster.set_basic(SKILL_MOC)

	var base := _player.global_position
	var from := base + spawn_offset + Vector3.UP * fly_height
	var mid_stop := base + cutscene_end_offset + Vector3.UP * fly_height
	var final_stop := base + stop_offset + Vector3.UP * fly_height
	_spawn_bee(from, base)
	# Nhân vật quay mặt về phía con ong sắp tới (+Z: phía trước người chơi)
	_player.change_direction(BaseCharacter.direction_to(base, final_stop, _player.use_8_directions))

	# Đặt góc máy sau lưng con ong ở khoảng xa (giữa điểm xuất phát và điểm cuối cutscene)
	var cam_anchor := from.lerp(mid_stop, 0.35)
	_pcam = _make_pcam(cam_anchor, base)
	var cs := _make_cutscene(mid_stop)
	add_child(cs)                                # play_on_ready: tự nhờ CutsceneDirector chiếu
	while true:
		var ended: Node = await EventBus.cutscene_ended
		if ended == cs:
			break
	cs.queue_free()
	if is_instance_valid(_pcam):
		_pcam.queue_free()
	if not is_instance_valid(_bee):
		queue_free()
		return

	# Kết thúc cutscene (hoặc người chơi bỏ qua): đưa ong tới rìa màn hình rồi bay tiếp vào trước mặt người chơi.
	if _bee_tween and _bee_tween.is_valid():
		_bee_tween.kill()
	_bee.global_position = mid_stop
	_bee.home_position = mid_stop
	_face_bee_immediately(_bee, base, _bee.anim_run)
	_lock_player_move(true)

	# Ong bay vào màn hình người chơi đồng thời cú tung vòng Quấn quanh chặn đứng chuyển động của nó.
	await _fly_in_and_entangle(final_stop, base)
	if not is_instance_valid(_bee):
		queue_free()
		return
	_step = Step.SHOOT_HOA if _basic_element() == Constants.Element.HOA else Step.SWITCH_HOA
	EventBus.reaction_triggered.connect(_on_reaction_triggered)

func _begin_bee_flight(to_pos: Vector3, duration: float, look_to: Vector3) -> void:
	if not is_instance_valid(_bee):
		return
	if _bee_tween and _bee_tween.is_valid():
		_bee_tween.kill()
	_face_bee_immediately(_bee, look_to, _bee.anim_run)
	_bee_tween = create_tween()
	_bee_tween.tween_property(_bee, "global_position", to_pos, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bee_tween.tween_callback(func() -> void:
		if is_instance_valid(_bee):
			_bee.home_position = to_pos)

## Con ong tutorial: không bị cutscene / hội thoại giữ hay nhả (tutorial tự giữ), không thể chết
## tới khi phản ứng Quấn quanh + Cháy kích lên.
func _spawn_bee(at: Vector3, look_to: Vector3) -> void:
	_bee = bee_scene.instantiate() as EnemyCharacter
	_bee.name = "TutorialBee"
	get_tree().current_scene.add_child(_bee)
	_bee.global_position = at
	_bee.home_position = at
	_bee.remove_from_group(Constants.Groups.WORLD_HOLD)
	if _bee.health:
		_bee.health.min_health = 1.0
	# Áp hướng & animation bay NGAY TRƯỚC khi set_held(true) để sprite hướng về người chơi.
	_face_bee_immediately(_bee, look_to, _bee.anim_run)
	_bee.set_held(true)                          # AI dừng, vẫn chạy animation (animate_when_held)

## Áp hướng và animation ngay lập tức (không chờ _physics_process, vì con ong bị set_held).
func _face_bee_immediately(bee: EnemyCharacter, look_to: Vector3, anim_base := "") -> void:
	var dir := BaseCharacter.direction_to(bee.global_position, look_to, bee.use_8_directions)
	bee.change_direction(dir)
	bee.direction = dir
	bee._apply_direction()
	var base_name := anim_base if anim_base != "" else bee.anim_idle
	var anim := bee.resolve_animation(base_name, dir)
	if bee.anim_player and anim != "":
		bee.anim_player.play(anim)

## Góc máy sau lưng con ong, nhìn về người chơi ở phía xa.
func _make_pcam(bee_pos: Vector3, player_pos: Vector3) -> PhantomCamera3D:
	var away := bee_pos - player_pos
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3.BACK
	var side := away.cross(Vector3.UP).normalized()
	var cam_pos := bee_pos + away * cam_back + side * cam_side
	cam_pos.y = player_pos.y + cam_height

	var pc := PhantomCamera3D.new()
	pc.name = "BeeTutorialCam"
	pc.priority = 0
	var player_pcam := get_tree().current_scene.get_node_or_null("GameCamera/PlayerPCamera") as PhantomCamera3D
	var res: Camera3DResource = null
	if player_pcam and player_pcam.camera_3d_resource:
		res = player_pcam.camera_3d_resource.duplicate() as Camera3DResource
	if res == null:
		res = Camera3DResource.new()
	res.fov = cam_fov
	pc.camera_3d_resource = res
	var tween := PhantomCameraTween.new()
	tween.duration = cam_blend_time
	tween.transition = PhantomCameraTween.TransitionType.SINE
	tween.ease = PhantomCameraTween.EaseType.EASE_IN_OUT
	pc.tween_resource = tween
	get_tree().current_scene.add_child(pc)
	pc.look_at_from_position(cam_pos, player_pos + Vector3.UP * look_height, Vector3.UP)
	return pc

## Các bước cutscene dựng bằng code (dùng lại các CutsceneStep sẵn có).
## Thứ tự: dải đen → phù thủy hỏi trước (ong còn ngoài màn hình)
## → máy quay lia ra sau lưng ong đồng thời ong bay tiến gần người chơi → cú đáp → trả camera về góc thường.
func _make_cutscene(mid_stop: Vector3) -> Cutscene:
	var cs := Cutscene.new()
	cs.name = "BeeSightingCutscene"
	cs.play_on_ready = true
	cs.once = false                              # tutorial tự nhớ bằng DONE_FLAG
	cs.save_id = "tutorial_bee_sighting"
	cs.world_mode = Cutscene.WorldMode.IGNORE_PLAYER

	var bars_in := LetterboxStep.new()
	bars_in.wait = false
	cs.add_child(bars_in)

	var witch_ask := DialogStep.new()
	witch_ask.timeline = timeline_witch
	witch_ask.auto_advance = true
	witch_ask.allow_skip = true
	cs.add_child(witch_ask)

	var launch_bee := _ActionStep.new()
	launch_bee.action = _begin_bee_flight.bind(mid_stop, cutscene_approach_time, _player.global_position)
	cs.add_child(launch_bee)

	var focus := CameraFocusStep.new()
	focus.pcam = _pcam
	cs.add_child(focus)

	var owl_reply := DialogStep.new()
	owl_reply.timeline = timeline_owl
	owl_reply.auto_advance = true
	owl_reply.allow_skip = true
	cs.add_child(owl_reply)

	var back := CameraSweepStep.new()
	back.duration = cam_return_time
	back.transition = PhantomCameraTween.TransitionType.SINE
	cs.add_child(back)

	var bars_out := LetterboxStep.new()
	bars_out.bars_in = false
	bars_out.wait = false
	cs.add_child(bars_out)
	return cs

# ---------------------------------------------------------------- 3. Ong bay vào màn hình → Cú chặn bằng Quấn quanh

func _fly_in_and_entangle(final_stop: Vector3, look_to: Vector3) -> void:
	_step = Step.AURA
	# Con ong tiếp tục bay tiến vào màn hình người chơi
	_begin_bee_flight(final_stop, final_approach_time, look_to)
	EventBus.owl_hint_requested.emit(aura_line)
	await get_tree().create_timer(aura_delay).timeout
	if not is_instance_valid(_bee):
		return
	var owl := get_tree().get_first_node_in_group(&"companion") as Node3D
	var center: Vector3 = owl.global_position if owl else _player.global_position + Vector3.UP
	# Tính bán kính vòng theo vị trí dừng của ong để vòng chạm đúng lúc ong tới nơi
	var flat := final_stop - center
	flat.y = 0.0
	var reach := maxf(flat.length(), 0.5)
	var time := reach / maxf(aura_speed, 0.1)

	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", shake_strength, shake_time)
	_spawn_ring(center, reach, time, 1.0)
	_spawn_ring(center, reach * 0.8, time, 0.5)     # vòng mờ bên trong cho có độ dày
	await get_tree().create_timer(time).timeout
	if is_instance_valid(_bee):
		if _bee_tween and _bee_tween.is_valid():
			_bee_tween.kill()                    # chặn đứng chuyển động của ong ngay khi vòng chạm tới
		_bee.home_position = _bee.global_position
		_face_bee_immediately(_bee, look_to, _bee.anim_idle)
		_entangle_bee(owl)

## Vòng sáng phẳng nở từ cú ra tới bán kính reach trong time giây rồi mờ đi.
func _spawn_ring(center: Vector3, reach: float, time: float, alpha: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(aura_color, aura_color.a * alpha)
	torus.material = mat
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = center
	ring.scale = Vector3(0.3, 1.0, 0.3)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(reach, 1.0, reach), time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(ring.queue_free)
	return ring

## Áp hiệu ứng Quấn quanh (dùng đúng entangle.tres có VFX dây leo + tag &"entangle",
## kéo dài thời gian và khóa hành động cho tới khi người chơi kích tương tác),
## rồi nhả set_held để con ong nhận đạn được.
func _entangle_bee(owl: Node) -> void:
	var entangle := ENTANGLE_STATUS.duplicate() as StatusData
	entangle.duration = 3600.0
	entangle.blocks_actions = true
	if _bee.status:
		_bee.status.apply(entangle, owl)
	_bee.set_held(false)
	if _bee.hit_flash:
		_bee.hit_flash.flash()

# ---------------------------------------------------------------- 4. Hướng dẫn đổi Hỏa & bắn

func _on_reaction_triggered(target: Node, reaction_id: StringName, _pos: Vector3, _stacks: int) -> void:
	if target != _bee or reaction_id != REACTION_ID or _step == Step.FINISHED:
		return
	_finish()

func _finish() -> void:
	_step = Step.FINISHED
	_hide_prompt()
	_lock_player_move(false)
	WorldState.set_flag(DONE_FLAG, true)
	await get_tree().create_timer(0.45).timeout   # chữ "BÙNG CHÁY!" kịp bật lên trước
	if is_instance_valid(_bee) and _bee.health and not _bee.health.is_dead:
		_bee.health.min_health = 0.0
		if _bee.status:
			_bee.status.remove(ENTANGLE_STATUS.id)
		_bee.kill(_player)
	await get_tree().create_timer(1.0).timeout
	EventBus.owl_hint_requested.emit(line_outro_1)
	EventBus.owl_hint_requested.emit(line_outro_2)
	queue_free()

# ---------------------------------------------------------------- tiện ích

func _lock_player_move(on: bool) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.block_movement(MOVE_BLOCK_SOURCE, on)
	_player.block_dash(MOVE_BLOCK_SOURCE, on)

func _basic_element() -> Constants.Element:
	if _caster == null or _caster.basic == null or _caster.basic.data == null:
		return Constants.Element.NONE
	return _caster.basic.data.element

func _show_prompt(text: String) -> void:
	if text == _prompt:
		return
	_prompt = text
	EventBus.owl_prompt_shown.emit(text)

func _hide_prompt() -> void:
	if _prompt == "":
		return
	_prompt = ""
	EventBus.owl_prompt_hidden.emit()
