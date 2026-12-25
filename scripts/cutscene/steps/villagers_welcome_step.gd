class_name VillagersWelcomeStep
extends CutsceneStep

## Dân làng bước vài bước về phía người chơi rồi mừng: người vẫy tay, người cười.
## Bước này xong là cảnh chạy tiếp (vd. mở thoại), dân làng vẫn mừng ở nền cho tới khi
## cutscene kết thúc, lúc đó mỗi người tự đi về chỗ cũ.

@export var npcs: Array[NPCCharacter] = []
## Animation mừng, chia lần lượt cho dân làng theo thứ tự trong npcs.
@export var cheer_anims: PackedStringArray = ["wave", "laugh"]

@export_group("Bước lại gần")
## Mỗi người đi tối đa bao xa (mét).
@export var walk_distance := 3.5
## Không lại gần người chơi hơn khoảng này (mét).
@export var stop_distance := 3.0
## Nhân với tốc độ đi bộ trong NPCData, để cảnh gọn hơn.
@export var speed_scale := 1.3
## Quá lâu (vướng nhà, hàng rào) thì đứng lại mừng luôn (giây).
@export var max_walk_time := 3.0

@export_group("Mừng")
## Ngắm dân làng mừng bao lâu rồi mới sang bước kế (giây).
@export var cheer_time := 1.8
## Mỗi lượt chạy animation mấy vòng, xong đứng nghỉ một chút rồi mừng tiếp.
@export var loops_per_cheer := 2
@export var rest_min := 0.5
@export var rest_max := 1.4

class Villager:
	var npc: NPCCharacter
	var fsm: FSM
	var dest: Vector3
	var anim := ""
	var walking := true
	var loops_left := 0
	var timer := 0.0                     # còn bao lâu thì hết vòng mừng / lượt nghỉ

var _villagers: Array[Villager] = []
var _player: Node3D
var _time := 0.0

func _ready() -> void:
	set_physics_process(false)

func run() -> void:
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if _player == null:
		return
	EventBus.cutscene_ended.connect(_on_cutscene_ended)
	for i in npcs.size():
		if is_instance_valid(npcs[i]):
			_villagers.append(_take(npcs[i], cheer_anims[i % cheer_anims.size()]))
	set_physics_process(true)
	while _villagers.any(func(v: Villager) -> bool: return v.walking):
		await get_tree().physics_frame
	await get_tree().create_timer(cheer_time).timeout

## Tạm lấy quyền điều khiển từ FSM của NPC.
func _take(n: NPCCharacter, anim: String) -> Villager:
	var v := Villager.new()
	v.npc = n
	v.fsm = n.fsm
	v.anim = anim
	n.fsm = null
	var to := _player.global_position - n.global_position
	to.y = 0.0
	v.dest = n.global_position + to.normalized() * clampf(to.length() - stop_distance, 0.0, walk_distance)
	n.play(n.anim_walk)
	return v

func _physics_process(delta: float) -> void:
	_time += delta
	for v in _villagers:
		if not is_instance_valid(v.npc):
			v.walking = false
		elif v.walking:
			_walk(v)
		else:
			_cheer(v, delta)

func _walk(v: Villager) -> void:
	var speed := (v.npc.data.walk_speed if v.npc.data else 1.5) * speed_scale
	if v.npc.move_to_point(v.dest, speed, 0.15) or _time >= max_walk_time:
		v.walking = false
		v.npc.stop_moving()
		v.npc.play(v.npc.anim_idle)
		v.npc.face_direction(_player.global_position - v.npc.global_position, true)
		v.loops_left = loops_per_cheer
		v.timer = randf_range(0.0, 0.35)         # lệch nhịp nhau, không mừng đồng loạt

func _cheer(v: Villager, delta: float) -> void:
	v.timer -= delta
	if v.timer > 0.0:
		return
	if v.loops_left < 0:
		v.loops_left = loops_per_cheer           # nghỉ xong, mừng lượt mới
	if v.loops_left == 0:
		v.loops_left = -1
		v.npc.clear_overlay_animation()
		v.timer = randf_range(rest_min, rest_max)
		return
	v.loops_left -= 1
	v.timer = v.npc.get_animation_length(v.anim)
	# Chạy lại từng vòng vì "wave" không lặp. Dư 0,1 s để không lộ dáng đứng giữa hai vòng.
	v.npc.play_overlay_animation(v.anim, v.timer + 0.1)

func _on_cutscene_ended(cutscene: Node) -> void:
	if cutscene != get_parent():
		return
	EventBus.cutscene_ended.disconnect(_on_cutscene_ended)
	set_physics_process(false)
	for v in _villagers:
		if is_instance_valid(v.npc):
			_give_back(v)
	_villagers.clear()

## Trả NPC cho FSM rồi cho đi về chỗ cũ.
func _give_back(v: Villager) -> void:
	v.npc.clear_overlay_animation()
	v.npc.stop_moving()
	v.npc.fsm = v.fsm
	if v.fsm == null:
		return
	var back: FSMState = v.fsm.states.get("returnhome", v.fsm.states.get("idle"))
	if v.fsm.current_state == back:
		v.npc.play(v.npc.anim_walk)              # FSM không vào lại state đang chạy nên tự đổi animation
	else:
		v.fsm.change_state(back)
