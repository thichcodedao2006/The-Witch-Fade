# res://npc/core/npc_character.gd
class_name NPCCharacter
extends BaseCharacter

## Phần chung của mọi NPC: dữ liệu, nói chuyện (chọn hội thoại theo cờ WorldState, chạy Dialogic),
## đi theo, phát hiện quái.
## KIỂU DI CHUYỂN do lớp con quyết định (LandNPC, FlyingNPC) bằng cách ghi đè
## move_to_point() và is_path_blocked(). State chỉ quyết định KHI NÀO làm gì.

signal talk_started(by: Node3D)
signal talk_ended
signal left_scene

@export var data: NPCData
## Đặt khi thả vào map: kéo các Marker3D vào. Ưu tiên hơn đi lòng vòng ngẫu nhiên.
@export var patrol_points: Array[Node3D] = []
## Cờ này đã bật thì NPC không xuất hiện nữa (vd. thương đội đã rời đi).
@export var despawn_flag := ""
## NPC chỉ có mặt từ khi cờ này bật (vd. thương đội đã về tới chợ). Trống = luôn có mặt.
@export var spawn_flag := ""
## Còn sợ (state Scared) cho tới khi cờ này bật, vd. "moc.ambush.cleared". Trống = không dùng.
@export var scared_until_flag := ""

@export_group("Nói chuyện")
## State cho phép nói chuyện (tên node trong States, chữ thường). Ngoài các state này: không hiện nút.
## Mặc định: đứng yên, đi dạo, đang sinh hoạt, đứng sợ tại chỗ (thoại "cứu với"), đi theo người chơi.
@export var talk_states: PackedStringArray = ["idle", "wander", "routine", "scared", "follow"]
## Cần MỌI cờ này mới nói chuyện được (vd. chỉ mở lời sau một sự kiện). Trống = không cần.
@export var talk_require_flags: Array[String] = []

@export_group("Tên animation")
@export var anim_idle: String = Constants.Anim.IDLE
@export var anim_walk: String = Constants.Anim.RUN
@export var anim_run: String = Constants.Anim.RUN
@export var anim_scared: String = Constants.Anim.SCARED

@export_group("Node trong scene")
@export var interactable: Interactable
@export var threat_area: Area3D

@export_group("Hướng mặt")
## Hướng mới phải giữ liên tục chừng này giây mới quay theo (giây).
## Đi thẳng tới đích: quay gần như ngay. Hướng dao động qua lại ở ranh giới: không quay → hết giật.
@export var face_settle_time := 0.12

## Lịch sinh hoạt, do node NPCRoutine trong map tự gắn vào. null = không có.
var routine: NPCRoutine = null
var follow_target: Node3D = null
var home_position := Vector3.ZERO
var patrol_index := 0
var talk_partner: Node3D = null
var leave_point := Vector3.ZERO

var _threats: Array[Node3D] = []
var _my_timeline := ""
var _pending_face := ""
var _pending_since := 0.0

func _ready() -> void:
	if despawn_flag != "" and WorldState.is_set(despawn_flag):
		queue_free()
		return
	home_position = global_position
	add_to_group(DistanceSleep.GROUP)
	can_rest = true
	if threat_area:
		threat_area.body_entered.connect(_on_threat_entered)
		threat_area.body_exited.connect(_on_threat_exited)
	if interactable:
		interactable.interacted.connect(_on_interacted)
		interactable.condition = can_talk
	DialogManager.dialog_ended.connect(_on_dialog_ended)
	sprite.texture_changed.connect(_sync_sheet)
	if fsm == null and has_node("States/Idle"):
		fsm = FSM.new(self, $States, $States/Idle, false)
	super._ready()
	if spawn_flag != "" and not WorldState.is_set(spawn_flag):
		_wait_for_spawn_flag()

## Sheet của lính canh tách hai ảnh, animation đổi qua lại; vật liệu bảng màu không tự theo ảnh của sprite.
func _sync_sheet() -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat and sprite.texture:
		mat.set_shader_parameter(&"sprite_texture", sprite.texture)

## Ẩn và ngừng hẳn (kể cả va chạm) cho tới khi spawn_flag bật.
func _wait_for_spawn_flag() -> void:
	remove_from_group(DistanceSleep.GROUP)       # nhóm này đánh thức NPC khi người chơi lại gần
	set_asleep(true)
	hide()
	EventBus.flag_changed.connect(_on_spawn_flag_changed)

func _on_spawn_flag_changed(_flag: String, _value: Variant) -> void:
	if not WorldState.is_set(spawn_flag):
		return
	EventBus.flag_changed.disconnect(_on_spawn_flag_changed)
	show()
	set_asleep(false)
	add_to_group(DistanceSleep.GROUP)

# =================== Nói chuyện ===================

func _on_interacted(by: Node3D) -> void:
	if fsm == null or not fsm.states.has("talk") or not can_talk():
		return
	if fsm.current_state == fsm.states.get("flee"):
		return                                   # đang sợ, không nói chuyện
	var d := pick_dialog()
	if d == null:
		return
	talk_partner = by
	fsm.change_state(fsm.states.talk)
	_my_timeline = d.timeline
	talk_started.emit(by)
	DialogManager.speaker_npc = self
	DialogManager.start(d.timeline)

func _on_dialog_ended(timeline: String) -> void:
	if timeline != _my_timeline:
		return                                   # hội thoại của NPC khác
	_my_timeline = ""
	end_talk()

## Có nói chuyện được lúc này không:
## - đang ở state yên bình (talk_states), không chạy loạn / về nhà / rời đi / bị cutscene điều khiển;
## - không có quái trong tầm (trừ khi đang đứng sợ tại chỗ: thoại kêu cứu);
## - đủ cờ talk_require_flags;
## - có ít nhất một hội thoại đang thỏa điều kiện cờ (chưa mở khóa thì không hiện nút).
func can_talk() -> bool:
	if fsm == null or fsm.current_state == null or not fsm.states.has("talk"):
		return false
	var state := fsm.current_state
	if not (String(state.name).to_lower() in talk_states):
		return false
	if has_threat() and state != fsm.states.get("scared"):
		return false
	for f in talk_require_flags:
		if not WorldState.is_set(f):
			return false
	return pick_dialog() != null

## Hội thoại ưu tiên cao nhất đang thỏa điều kiện cờ WorldState.
func pick_dialog() -> NPCDialog:
	if data == null:
		return null
	var best: NPCDialog = null
	for d in data.dialogs:
		if d and d.is_available() and (best == null or d.priority > best.priority):
			best = d
	return best

func end_talk() -> void:
	talk_partner = null
	talk_ended.emit()
	if fsm and fsm.current_state == fsm.states.get("talk"):
		fsm.change_state(fsm.states.follow if is_following() else fsm.states.idle)

# =================== Rời đi ===================

## Đi tới point rồi biến mất (state Leave). Cần node States/Leave.
func leave(point: Vector3) -> void:
	assert(fsm != null and fsm.states.has("leave"), "%s: thiếu state States/Leave" % name)
	leave_point = point
	talk_partner = null
	fsm.change_state(fsm.states.leave)

## State Leave gọi khi đã ra khỏi màn hình hoặc tới nơi.
func finish_leave() -> void:
	left_scene.emit()
	queue_free()

# =================== Đi theo ===================

func start_following(target: Node3D) -> void:
	follow_target = target

func stop_following() -> void:
	follow_target = null

func is_following() -> bool:
	return follow_target != null and is_instance_valid(follow_target)

func is_scared() -> bool:
	return scared_until_flag != "" and not WorldState.is_set(scared_until_flag)

# =================== Sinh hoạt ===================

func has_routine() -> bool:
	return is_instance_valid(routine) and routine.is_active() and fsm.states.has("routine")

# =================== Ngủ khi ở xa ===================

## Chỉ ngủ khi đang đứng chờ, đi dạo hoặc sinh hoạt. Đang đi theo, nói chuyện, sợ, chạy trốn, về nhà hay rời đi mà dừng
## giữa chừng thì nhiệm vụ kẹt. fsm = null: một bước cutscene đang tự điều khiển NPC.
func can_sleep() -> bool:
	if fsm == null or is_following() or is_scared() or has_threat() or talk_partner != null:
		return false
	if has_routine() and routine.keeps_awake():
		return false
	# Trạng thái HẸN chứ không phải đang chạy: FSM của NPC ngủ không chạy nên leave(), end_talk()… chỉ mới hẹn.
	return fsm.get_pending_state() in [fsm.states.get("idle"), fsm.states.get("wander"), fsm.states.get("routine")]

# =================== Quái ===================

## Hướng thoát trung bình khỏi MỌI quái trong tầm (trung bình các vector đơn vị quái → NPC).
## Dài gần 1: quái dồn một phía, chạy được. Gần 0: quái vây nhiều phía.
func escape_vector() -> Vector3:
	if not has_threat():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for t in _threats:
		var away := global_position - t.global_position
		away.y = 0.0
		if away.length() > 0.01:
			sum += away.normalized()
	return sum / _threats.size()

func threat_count() -> int:
	return _threats.size() if has_threat() else 0

func _on_threat_entered(body: Node3D) -> void:
	if body.is_in_group(Constants.Groups.ENEMY) and not _threats.has(body):
		_threats.append(body)

func _on_threat_exited(body: Node3D) -> void:
	_threats.erase(body)

func has_threat() -> bool:
	_threats = _threats.filter(func(t): return is_instance_valid(t) and not _is_dead(t))
	return not _threats.is_empty()

func should_flee() -> bool:
	return data != null and data.can_flee and has_threat()

func nearest_threat() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for t in _threats:
		if is_instance_valid(t):
			var d := flat_distance(t.global_position)
			if d < best_d:
				best_d = d
				best = t
	return best

func _is_dead(n: Node) -> bool:
	var h := n.get_node_or_null("HealthComponent") as HealthComponent
	return h != null and h.is_dead

# =================== Di chuyển (lớp con ghi đè) ===================

func can_wander() -> bool:
	return not patrol_points.is_empty() or \
		(data != null and data.idle_behavior == NPCData.IdleBehavior.WANDER and data.wander_radius > 0.0)

func next_wander_point() -> Vector3:
	if not patrol_points.is_empty():
		var p := patrol_points[patrol_index % patrol_points.size()].global_position
		patrol_index = (patrol_index + 1) % patrol_points.size()
		return p
	var r := data.wander_radius if data else 0.0
	var angle := randf() * TAU
	return home_position + Vector3(cos(angle), 0.0, sin(angle)) * sqrt(randf()) * r

## Di chuyển tới point trên mặt phẳng ngang. Trả về true khi đã tới.
## Bản gốc: đi thẳng. LandNPC thêm tránh tường / vực, FlyingNPC thêm giữ độ cao.
func move_to_point(point: Vector3, speed: float, arrive_distance := 0.3) -> bool:
	var to := point - global_position
	to.y = 0.0
	if to.length() <= arrive_distance:
		stop_moving()
		return true
	var dir := to.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	face_direction(dir)
	return false

func stop_moving() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

## Đường phía trước có bị chặn không. Lớp con ghi đè; bản gốc: chỉ khi đụng tường.
func is_path_blocked() -> bool:
	return is_on_wall()

## Quay mặt theo hướng dir. Hướng mới phải ổn định face_settle_time giây mới đổi,
## để không lắc giữa hai hướng kề nhau. force = true: quay ngay (nói chuyện, cutscene…).
func face_direction(dir: Vector3, force := false) -> void:
	dir.y = 0.0
	if dir.length() <= 0.01:
		return
	var want := BaseCharacter.direction_to(global_position, global_position + dir, use_8_directions)
	if want == direction:
		_pending_face = ""
		return
	if force or face_settle_time <= 0.0:
		_pending_face = ""
		change_direction(want)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if want != _pending_face:
		_pending_face = want                     # hướng mới vừa xuất hiện: bắt đầu đếm
		_pending_since = now
		return
	if now - _pending_since >= face_settle_time:
		_pending_face = ""
		change_direction(want)

func flat_distance(to: Vector3) -> float:
	var d := to - global_position
	d.y = 0.0
	return d.length()

func play(anim: String) -> void:
	if anim != "":
		change_animation(anim)

## Chạy animation "phủ" giữa lúc thoại (signal "npc_anim"), theo hướng đang nhìn người chơi.
## seconds <= 0 → lấy độ dài animation. Trả về số giây thực chạy (0 nếu không có animation).
func play_dialog_anim(anim: String, seconds := 0.0) -> float:
	if seconds <= 0.0:
		seconds = get_animation_length(anim)
	if seconds <= 0.0:
		return 0.0
	play_overlay_animation(anim, seconds)
	return seconds
