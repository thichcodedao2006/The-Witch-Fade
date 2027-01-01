class_name RepairEscort
extends Cutscene

## SQ-MOC-07, hộ tống đội sửa lò rèn, hai cảnh trên cùng một node:
## 1. Nhận nhiệm vụ → banner → màn hình tối dần → xe đi từ cuối cầu về làng, người chơi đi sau → đất rung, bọ cạp chui
##    lên lật xe → trả điều khiển để đánh.
## 2. Hạ hết bọ cạp (cleared_flag) → hai người thợ đứng dậy, hỏi thăm → màn hình tối → tất cả tới lò rèn (arrived_flag).
## Sau đó hai người thợ gõ búa sửa lò repair_time giây thì bật repaired_flag. Rời map hoặc tải lại game thì coi như đã xong.
## trigger_flag được lưu: tải lại game thì xe, hai người thợ và bọ cạp có mặt sẵn đúng đoạn đang dở.
## Đặt once = false: node phải ở lại sau cảnh 1 để đếm bọ cạp.

## Vị trí trong crew, cũng là vị trí trong BUBBLE_OFFSETS.
enum { FOREMAN, APPRENTICE }

## Thoại nhỏ trên đường, mỗi câu cách nhau road_chat_gap giây.
const ROAD_LINES := [
	[FOREMAN, "Haizz... mệt quá. Cái lưng già của tôi..."],
	[APPRENTICE, "Cố lên nào ông chủ, chúng ta sắp đến nơi rồi!"],
	[FOREMAN, "Câu đó cậu nói từ lúc còn trên cầu rồi..."],
	[APPRENTICE, "Lần này là thật mà! Qua khúc này là thấy làng!"],
]
const LINE_ALARM := "Chuyện... chuyện gì đang xảy ra vậy?!"
## Lúc xe chạy hai người thợ nằm trong sprite xe, nên đuôi bong bóng tính từ gốc xe (m).
const BUBBLE_OFFSETS := [Vector3(1.75, 2.15, 0.0), Vector3(-1.35, 2.15, 0.0)]

@export_group("Đoàn xe")
@export var cart: NPCCharacter
## Hai người thợ. Lúc xe đang đi thì ẩn, vì anim "pull" của xe đã vẽ sẵn cả hai.
@export var crew: Array[NPCCharacter] = []
@export var camera: PhantomCamera3D
## Đường xe đi: marker này rồi tới các Marker3D con, từ trên xuống. Điểm cuối là chỗ bị phục kích.
## Sheet xe chỉ vẽ ba hướng: phải, chéo lên phải, lên.
@export var road: Node3D
@export var travel_speed := 2.0
## Quá lâu mà xe chưa tới nơi (kẹt địa hình) thì phục kích luôn tại chỗ (giây).
@export var max_travel_time := 18.0
## Người chơi đi sau xe chừng này mét.
@export var follow_distance := 5.0

@export_group("Nhịp cảnh")
## Chờ banner "Nhiệm vụ mới" hiện xong rồi mới tối màn hình (giây).
@export var banner_time := 3.0
@export var fade_time := 0.8
@export var road_chat_gap := 4.4

@export_group("Phục kích")
@export var scorpion_scene: PackedScene
@export var dust_scene: PackedScene
## Cụm đất nhô lên ở mỗi chỗ bọ cạp sắp chui ra.
@export var mound_scene: PackedScene
## Mỗi marker một con. Con đầu tiên lật xe.
@export var scorpion_spots: Array[Node3D] = []
## Chỗ hai người thợ ngồi thụp, cùng thứ tự với crew.
@export var crew_spots: Array[Node3D] = []
@export var ambush_timeline := "repair_escort_ambush"
@export var ambushed_flag := "moc.escort.ambushed"
@export var cleared_flag := "moc.escort.ambush_cleared"
## Đất rung chừng này giây (Phụ thợ kêu lên) rồi các cụm đất mới nhô lên.
@export var alarm_time := 1.8
@export var rumble_time := 1.4
@export var emerge_time := 0.55
## Bọ cạp bắt đầu trồi từ độ sâu này (mét): phải lớn hơn chiều cao sprite.
@export var emerge_depth := 3.4

@export_group("Về lò rèn")
## Hạ con cuối xong, hai người thợ đứng dậy chừng này giây rồi mới vào thoại. Phải đủ cho xác tan hết,
## vì vào cảnh là quái bị giữ, xác nằm lại suốt cuộc thoại.
@export var stand_up_time := 2.8
@export var talk_distance := 2.0
@export var after_timeline := "repair_escort_after"
## Chỗ đứng ở lò rèn (mũi tên xanh dương = hướng mặt). Xe chỉ có hình đậu ở hướng phải và chéo xuống phải.
@export var forge_cart: Node3D
@export var forge_crew: Array[Node3D] = []
@export var forge_player: Node3D
@export var arrived_flag := "moc.escort.arrived"
@export var repair_time := 120.0
@export var repaired_flag := "moc.forge.repaired"

var _alive: Array[EnemyCharacter] = []
var _mounds: Array[EarthMound] = []
var _bubble: TWFOwlBubble
var _on_road := false

func _ready() -> void:
	assert(crew.size() == crew_spots.size() and crew.size() == forge_crew.size(),
		"%s: crew, crew_spots và forge_crew phải cùng số lượng" % name)
	EventBus.entity_died.connect(_on_entity_died)
	if WorldState.is_set(trigger_flag):
		_restore.call_deferred()                 # chờ các NPC _ready xong
	super._ready()

## Nhiệm vụ và cờ được bật giữa hội thoại: chờ thoại đóng, banner hiện xong rồi mới chiếu.
func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag != trigger_flag or not value:
		return
	while DialogManager.is_running():
		await DialogManager.dialog_ended
	CutsceneDirector.hold_controls()             # DialogManager vừa mở khóa
	await get_tree().create_timer(banner_time).timeout
	CutsceneDirector.play(self)

func run_steps() -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if player == null:
		push_warning("%s: không tìm thấy Player" % name)
		_restore()
		return
	if WorldState.is_set(cleared_flag):
		await _go_to_forge(player)
	else:
		await _escort(player)

func _escort(player: PlayerCharacter) -> void:
	var fsm := cart.fsm
	cart.set_asleep(false)
	cart.fsm = null                              # tạm lấy xe khỏi FSM, như HorseRide làm với ngựa
	player.add_collision_exception_with(cart)
	_add_bubble()

	await _travel(player)
	await _ambush()

	_bubble.get_parent().get_parent().queue_free()
	cart.fsm = fsm
	player.clear_scripted_move()
	for m in _mounds:
		m.sink()                                 # trả lại mặt đất trống cho trận đánh
	_mounds.clear()
	WorldState.set_flag(ambushed_flag, true)
	player.remove_collision_exception_with(cart)
	await CutsceneDirector.release_camera()
	# Trong cảnh, quái không được nhắm người chơi. Hết bảo vệ là lao vào ngay.
	CutsceneDirector.player_protection_changed.connect(_alert_scorpions.unbind(1), CONNECT_ONE_SHOT)

# =================== Trên đường ===================

func _travel(player: PlayerCharacter) -> void:
	var points := WalkPath.points(road)
	await GameManager.fade_to(1.0, fade_time)
	for n in crew:
		n.hide()
	_put(cart, points[0])
	cart.face_direction(points[1] - points[0], true)
	cart.anim_player.speed_scale = travel_speed / cart.data.walk_speed
	cart.play(cart.anim_walk)
	GameManager.teleport_player(Ground.snap(cart, points[0] - (points[1] - points[0]).normalized() * follow_distance))
	await CutsceneDirector.focus_camera(camera)
	for i in 3:
		await get_tree().physics_frame           # camera và animation kịp cập nhật dưới màn đen
	GameManager.fade_to(0.0, fade_time)

	player.walk_to_point(_behind(points), travel_speed / player.get_move_speed(),
		minf(WalkPath.length_from(points[0], points) / travel_speed, max_travel_time))
	_on_road = true
	_chat_on_road()
	var time := 0.0
	for point in points.slice(1):
		while not cart.move_to_point(point, travel_speed):
			await get_tree().physics_frame
			time += get_physics_process_delta_time()
			if time > max_travel_time:
				cart.stop_moving()
				return

func _chat_on_road() -> void:
	for line: Array in ROAD_LINES:
		await get_tree().create_timer(road_chat_gap).timeout
		if not _on_road:
			return
		_say(line[0], line[1])

func _say(who: int, text: String) -> void:
	_bubble.clear()
	_bubble.world_offset = BUBBLE_OFFSETS[who]
	_bubble.say(text)

## HUD ẩn trong cảnh nên bong bóng nằm ở lớp riêng, dưới màn đen của GameManager.
func _add_bubble() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var screen := Control.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	TWFUI.fit_control(screen, TWFUI.screen_size(self))
	_bubble = TWFOwlBubble.new()
	_bubble.speaker = cart
	screen.add_child(_bubble)

## Chỗ người chơi dừng: sau xe follow_distance mét, trên đoạn đường cuối.
func _behind(points: PackedVector3Array) -> Vector3:
	return Ground.snap(cart, points[-1] - (points[-1] - points[-2]).normalized() * follow_distance)

# =================== Phục kích ===================

func _ambush() -> void:
	# Xe khựng lại, đất rung, Phụ thợ kêu lên, rồi các cụm đất nhô lên ở chỗ bọ cạp sắp chui ra
	_on_road = false
	cart.anim_player.pause()
	ScreenFX.rumble(2.5, alarm_time + rumble_time)
	_say(APPRENTICE, LINE_ALARM)
	await get_tree().create_timer(alarm_time).timeout
	for spot in scorpion_spots:
		_dust(spot.global_position, 1.6)
		var mound := mound_scene.instantiate() as EarthMound
		mound.position = Ground.snap(cart, spot.global_position)     # node cha nằm ở gốc map
		get_parent().add_child(mound)
		mound.rise(rumble_time)
		_mounds.append(mound)
	await get_tree().create_timer(rumble_time).timeout
	_bubble.clear()
	_spawn_scorpions()
	for s in _alive:
		s.hide()                                 # chưa tới lượt chui lên
	for i in _alive.size():
		_mounds[i].burst()
		_emerge(_alive[i])
		if i == 0:
			ScreenFX.shake(6.0)
			_settle(true)
		await get_tree().create_timer(0.35).timeout
	await get_tree().create_timer(1.1).timeout   # xe lật xong
	await _talk(ambush_timeline)

## Xe đổ, hai người thợ ngồi sợ cạnh xe cho tới khi cleared_flag bật. flip: chạy cảnh lật xe, không thì đổ sẵn.
func _settle(flip := false) -> void:
	cart.anim_player.speed_scale = 1.0
	cart.anim_idle = "wrecked"
	cart.face_direction(Vector3.RIGHT, true)     # sheet chỉ vẽ xe lật ở hướng phải
	cart.play("flip" if flip else "wrecked")
	for i in crew.size():
		var n := crew[i]
		if n.visible and n.scared_until_flag == cleared_flag:
			continue                             # đã ngồi từ lúc xe lật
		_put(n, crew_spots[i].global_position)
		n.face_direction(crew_spots[i].global_basis.z, true)
		n.scared_until_flag = cleared_flag
		n.show()

func _spawn_scorpions() -> void:
	for spot in scorpion_spots:
		var s := scorpion_scene.instantiate() as EnemyCharacter
		s.direction = BaseCharacter.direction_to(spot.global_position, cart.global_position)
		s.position = Ground.snap(cart, spot.global_position)     # node cha nằm ở gốc map
		get_parent().add_child(s)
		_alive.append(s)

## Trồi từ dưới đất lên. Tween trên node này vì bọ cạp đang bị cutscene giữ.
func _emerge(s: EnemyCharacter) -> void:
	_dust(s.global_position, 3.0)
	var mat := s.sprite.material_override as ShaderMaterial
	var bias: Variant = mat.get_shader_parameter(&"depth_bias")
	mat.set_shader_parameter(&"depth_bias", 0.0)                 # để đất che phần còn ở dưới
	var top := s.sprite.position.y
	s.sprite.position.y = top - emerge_depth
	s.show()
	var tw := create_tween()
	tw.tween_property(s.sprite, "position:y", top, emerge_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(mat.set_shader_parameter.bind(&"depth_bias", bias))

func _dust(pos: Vector3, size: float) -> void:
	for i in 3:
		var puff := dust_scene.instantiate() as GPUParticles3D
		get_parent().add_child(puff)
		puff.global_position = Ground.snap(cart, pos) + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.2, 0.8))
		puff.scale = Vector3.ONE * size
		puff.finished.connect(puff.queue_free)
		puff.restart()

func _alert_scorpions() -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	for s in _alive:
		s.alert(player)

func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not _alive.has(entity):
		return
	_alive.erase(entity)
	if not _alive.is_empty():
		return
	WorldState.set_flag(cleared_flag, true)
	await get_tree().create_timer(stand_up_time).timeout
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if player and not player.health.is_dead:     # chết cùng lúc: khu được nạp lại, _restore() lo phần còn lại
		CutsceneDirector.play(self)

# =================== Về lò rèn ===================

func _go_to_forge(player: PlayerCharacter) -> void:
	var near := crew[0]
	for n in crew:
		if n.flat_distance(player.global_position) < near.flat_distance(player.global_position):
			near = n
	if near.flat_distance(player.global_position) > talk_distance:
		var side := near.global_position.direction_to(player.global_position)
		await player.walk_to_point(near.global_position + side * talk_distance, 0.68, 4.0)
	player.change_direction(BaseCharacter.direction_to(player.global_position, near.global_position))
	for n in crew:
		n.face_direction(player.global_position - n.global_position, true)
	await _talk(after_timeline)
	await GameManager.fade_to(1.0, fade_time)
	_park_at_forge()
	GameManager.teleport_player(Ground.snap(cart, forge_player.global_position))
	player.change_direction(BaseCharacter.direction_to(Vector3.ZERO, forge_player.global_basis.z))
	_repair_forge(repair_time)
	for i in 3:
		await get_tree().physics_frame           # camera và animation kịp cập nhật dưới màn đen
	await GameManager.fade_to(0.0, fade_time)

## Xe đậu, hai người thợ đứng ở lò rèn.
func _park_at_forge() -> void:
	WorldState.set_flag(arrived_flag, true)
	_put(cart, forge_cart.global_position)
	cart.anim_idle = "parked"
	cart.face_direction(forge_cart.global_basis.z, true)
	cart.play(cart.anim_idle)
	for i in crew.size():
		_put(crew[i], forge_crew[i].global_position)
		_face_forge(i)
		crew[i].talk_ended.connect(_face_forge.bind(i))     # nói chuyện xong quay lại làm

func _face_forge(i: int) -> void:
	crew[i].face_direction(forge_crew[i].global_basis.z, true)

func _repair_forge(seconds: float) -> void:
	_set_crew_idle("hammer")
	await get_tree().create_timer(seconds, false).timeout
	_set_crew_idle("idle")
	WorldState.set_flag(repaired_flag, true)

func _set_crew_idle(anim: String) -> void:
	for n in crew:
		if n.fsm.current_state == n.fsm.states.idle:
			n.play(anim)
		n.anim_idle = anim

# =================== Dùng chung ===================

## Tải lại game sau khi đã bị phục kích.
func _restore() -> void:
	if WorldState.is_set(cleared_flag):
		var was_there := WorldState.is_set(arrived_flag)
		_park_at_forge()                         # thoát game giữa lúc hỏi thăm thì cũng coi như đã tới nơi
		if not WorldState.is_set(repaired_flag):
			_repair_forge(2.0 if was_there else repair_time)
		return
	_put(cart, WalkPath.points(road)[-1])
	_settle()
	WorldState.set_flag(ambushed_flag, true)
	_spawn_scorpions()

func _talk(timeline: String) -> void:
	DialogManager.start(timeline)
	while DialogManager.is_running():
		await DialogManager.dialog_ended
	CutsceneDirector.hold_controls()             # DialogManager vừa mở khóa

func _put(n: NPCCharacter, pos: Vector3) -> void:
	n.global_position = Ground.snap(n, pos)
	n.home_position = n.global_position
	n.stop_moving()
	n.reset_physics_interpolation()
