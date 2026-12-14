class_name EnemyGroup
extends Node3D

## Một nhóm quái đặt sẵn trong map, tính theo NHÓM chứ không theo loài:
## "bầy Ong đang vây thương đội" khác với "5 con Ong bất kỳ".
## Thả quái làm con của node này. Mỗi con đặt sẵn = 1 "chỗ" (slot): vị trí + điểm tuần.
## Quái hồi lại luôn sinh đúng chỗ của con đã chết, lấy từ PoolManager.

enum Respawn {
	NONE,      ## Chết là hết. Nạp lại khu vực thì có lại đủ (quái thường).
			   ## Có progress_counter / cleared_flag: nhớ con đã chết như QUEST.
	QUEST,     ## Không tự hồi. Con đã hạ được nhớ trong WorldState: chết / nạp lại khu chỉ hiện các con
			   ## còn lại (đầy máu), tiến độ giữ nguyên. Thoát game → về đúng như lúc lưu ở checkpoint.
	INTERVAL,  ## Chết sau respawn_interval giây thì sinh lại, chỉ khi chỗ sinh nằm ngoài màn hình.
}

class Slot:
	var scene: PackedScene
	var pos: Vector3
	var patrol_points: Array[Node3D] = []
	var enemy: EnemyCharacter = null
	var timer := -1.0                    # < 0: không chờ hồi

## Counter cộng mỗi lần một con trong nhóm chết. Nhật ký đọc để hiện 3/5.
@export var progress_counter := ""
## Cờ bật khi sạch nhóm. Lời thoại NPC đọc cờ này để đổi câu.
@export var cleared_flag := ""

@export_group("Đàn")
## Một con phát hiện người chơi (hoặc bị đánh) thì cả nhóm cùng đuổi.
@export var shared_aggro := false
## Mọi con lấy vị trí node này làm nhà. Bán kính lấy từ EnemyData.wander_radius.
@export var shared_home := false

@export_group("Quấy phá")
## Dân làng mà đàn này đuổi khi chưa thấy người chơi. Kéo các NPC vào. Trống = tắt.
@export var harass_targets: Array[Node3D] = []
## Bao lâu chia mục tiêu một lần (giây).
@export var harass_interval := 1.5

@export_group("Hồi sinh")
@export var respawn_mode := Respawn.NONE
## QUEST: quest này đã trả (quest.<id>.done) thì bỏ nhóm. Trống: chỉ dựa vào cleared_flag.
@export var quest_id: StringName = &""
## QUEST: người chơi chết khi nhóm chưa sạch → hiện lại đủ quái, progress_counter về 0.
## Mặc định TẮT: tiến độ giữ qua cái chết (xem persist_kills).
@export var reset_on_player_death := false
## Nhớ các con đã hạ (WorldState, lưu cùng save). Chỉ áp dụng khi nhóm có progress_counter
## hoặc cleared_flag và không phải INTERVAL. Lưu ý: nhớ theo THỨ TỰ con trong scene →
## thêm / xoá / đổi thứ tự quái của nhóm thì save cũ có thể ẩn nhầm con.
@export var persist_kills := true
## INTERVAL: số giây từ lúc chết tới lúc được sinh lại (± jitter).
@export var respawn_interval := 60.0
@export var respawn_jitter := 10.0
## INTERVAL: tới giờ mà chưa sinh được (đang trong màn hình, người chơi gần…) thì thử lại sau chừng này giây.
@export var retry_interval := 2.0
## INTERVAL: người chơi đứng gần hơn khoảng này (mét) thì chưa sinh.
@export var min_player_distance := 12.0
## INTERVAL: lề quanh chỗ sinh khi kiểm tra trong màn hình (mét): sprite cao / rộng.
@export var screen_margin := 2.0
## INTERVAL: tổng số lần sinh lại tối đa của nhóm. -1 = vô hạn.
@export var max_respawns := -1
## Chỉ sinh lại khi MỌI cờ này đã bật. Vd. "moc.miniboss.defeated": Ong chúa chết rồi mới có ong mới.
@export var require_flags: Array[String] = []
## Không sinh lại khi BẤT KỲ cờ nào bật.
@export var block_flags: Array[String] = []
## Kho pool. Quái của nhóm bị chỉnh khác scene gốc trong Inspector (data riêng…) thì đặt tag riêng
## để không trộn với quái cùng scene của nhóm khác.
@export var pool_tag: StringName = &""

var _alive: Array[Node] = []
var _slots: Array[Slot] = []
var _harass_timer := 0.0
var _respawned := 0

func _ready() -> void:
	if _is_finished() or _is_blocked():
		queue_free()                     # đã dọn sạch / quest đã xong / bị chặn bởi block_flags
		return
	var dead := _dead_slots()
	var index := 0
	for child in find_children("*", "EnemyCharacter", true, false):
		var e := child as EnemyCharacter
		var slot := Slot.new()
		slot.pos = e.global_position
		slot.patrol_points = e.patrol_points
		if e.scene_file_path != "":
			slot.scene = load(e.scene_file_path) as PackedScene
		else:
			push_warning("%s: %s không phải instance của scene, không hồi được" % [name, e.name])
		_slots.append(slot)
		if dead.has(index):
			e.queue_free()                   # đã hạ trước đó (trước khi chết / trước lần lưu)
		else:
			if slot.scene:
				PoolManager.adopt(e, slot.scene, pool_tag)   # chết thì về kho, hồi thì lấy lại chính nó
			_bind(e, slot)
		index += 1
	EventBus.entity_died.connect(_on_entity_died)
	if progress_counter != "":
		var want := -1
		if _persisting():
			want = dead.size()               # khớp tiến độ với số con thật sự đã hạ (cả save cũ)
		elif respawn_mode == Respawn.QUEST:
			want = 0                         # không nhớ: nạp khu là đủ quái → đếm lại từ 0
		if want >= 0 and int(WorldState.get_flag(progress_counter, 0)) != want:
			WorldState.set_flag(progress_counter, want)
	if _alive.is_empty():
		_clear()

func _physics_process(delta: float) -> void:
	if respawn_mode == Respawn.INTERVAL:
		_tick_respawns(delta)
	_tick_harass(delta)

# =================== Thành viên ===================

func _bind(e: EnemyCharacter, slot: Slot) -> void:
	slot.enemy = e
	slot.timer = -1.0
	_alive.append(e)
	if shared_home:
		e.home_position = global_position
	if shared_aggro and not e.alerted.is_connected(_on_member_alerted):
		e.alerted.connect(_on_member_alerted)

## Cắt quan hệ với nhóm (con này có thể được nhóm khác lấy lại từ pool).
func _unbind(e: Node) -> void:
	_alive.erase(e)
	var ec := e as EnemyCharacter
	if ec and ec.alerted.is_connected(_on_member_alerted):
		ec.alerted.disconnect(_on_member_alerted)

func _slot_of(e: Node) -> Slot:
	for s in _slots:
		if s.enemy == e:
			return s
	return null

func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity.is_in_group(Constants.Groups.PLAYER):
		_on_player_died()
		return
	if not _alive.has(entity):
		return                           # quái của nhóm khác
	_unbind(entity)
	var slot := _slot_of(entity)
	if slot:
		slot.enemy = null
		_mark_dead(_slots.find(slot))
		if respawn_mode == Respawn.INTERVAL and slot.scene:
			slot.timer = maxf(respawn_interval + randf_range(-respawn_jitter, respawn_jitter), 1.0)
	if progress_counter != "":
		WorldState.add_counter(progress_counter)
	if _alive.is_empty():
		_clear()

func _clear() -> void:
	if cleared_flag != "":
		WorldState.set_flag(cleared_flag, true)

func _is_finished() -> bool:
	if respawn_mode == Respawn.INTERVAL:
		return false                     # nhóm hồi theo giờ không bao giờ "xong"
	if cleared_flag != "" and WorldState.is_set(cleared_flag):
		return true
	return respawn_mode == Respawn.QUEST and quest_id != &"" and QuestManager.is_done(quest_id)

# =================== QUEST: reset khi người chơi chết ===================

func _on_player_died() -> void:
	if respawn_mode != Respawn.QUEST or not reset_on_player_death or _is_finished():
		return
	reset_group.call_deferred()

## Đưa nhóm về đủ quái như lúc mới nạp khu vực; progress_counter về 0.
## Con còn sống: về chỗ cũ, hồi đầy, bỏ mục tiêu. Chỗ trống: lấy quái từ pool.
func reset_group() -> void:
	for slot in _slots:
		var e := slot.enemy
		if is_instance_valid(e) and e.health and not e.health.is_dead:
			e.global_position = slot.pos
			e.reset_for_spawn()
			if shared_home:
				e.home_position = global_position
		else:
			slot.enemy = null
			_spawn(slot)
	if progress_counter != "":
		WorldState.set_flag(progress_counter, 0)
	if _persisting():
		WorldState.set_flag(_dead_key(), [])

# =================== Nhớ con đã hạ ===================

func _persisting() -> bool:
	return persist_kills and respawn_mode != Respawn.INTERVAL and _dead_key() != ""

## Khoá WorldState lưu danh sách chỗ (slot) đã bị hạ. Trống = nhóm không nhớ.
func _dead_key() -> String:
	if progress_counter != "":
		return progress_counter + ".dead_slots"
	if cleared_flag != "":
		return cleared_flag + ".dead_slots"
	return ""

func _dead_slots() -> Array[int]:
	var out: Array[int] = []
	if not _persisting():
		return out
	var raw: Variant = WorldState.get_flag(_dead_key(), [])
	if raw is Array:
		for v in raw:
			out.append(int(v))           # JSON đọc số nguyên thành số thực
	return out

func _mark_dead(index: int) -> void:
	if index < 0 or not _persisting():
		return
	var dead := _dead_slots()
	if dead.has(index):
		return
	dead.append(index)
	WorldState.set_flag(_dead_key(), dead)

# =================== INTERVAL: hồi theo giờ ===================

func _tick_respawns(delta: float) -> void:
	for slot in _slots:
		if slot.timer < 0.0:
			continue
		slot.timer -= delta
		if slot.timer > 0.0:
			continue
		if max_respawns >= 0 and _respawned >= max_respawns:
			slot.timer = -1.0            # hết lượt hồi
			continue
		if _can_respawn(slot) and _spawn(slot):
			_respawned += 1
		else:
			slot.timer = retry_interval

func _can_respawn(slot: Slot) -> bool:
	if not _flags_allow():
		return false
	if CutsceneDirector.is_world_held():
		return false
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player and player.global_position.distance_to(slot.pos) < min_player_distance:
		return false
	return not _is_on_screen(slot.pos)

func _is_blocked() -> bool:
	for f in block_flags:
		if WorldState.is_set(f):
			return true
	return false

func _flags_allow() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	return not _is_blocked()

## Chỗ sinh (kể cả lề quanh nó) có lọt vào khung hình camera không.
func _is_on_screen(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var m := screen_margin
	for off in [Vector3.ZERO, Vector3(m, 0, 0), Vector3(-m, 0, 0),
			Vector3(0, 0, m), Vector3(0, 0, -m), Vector3(0, m, 0)]:
		if cam.is_position_in_frustum(pos + off):
			return true
	return false

func _spawn(slot: Slot) -> bool:
	if slot.scene == null:
		return false
	var e := PoolManager.acquire(slot.scene, self, slot.pos, Callable(), pool_tag) as EnemyCharacter
	if e == null:
		return false
	e.patrol_points = slot.patrol_points
	_bind(e, slot)
	return true

# =================== Đàn / quấy phá ===================

func _tick_harass(delta: float) -> void:
	if harass_targets.is_empty() or _alive.is_empty():
		return
	_harass_timer -= delta
	if _harass_timer > 0.0:
		return
	_harass_timer = harass_interval
	var pool := harass_targets.filter(func(t): return is_instance_valid(t))
	if pool.is_empty():
		return
	for n in _alive:
		if is_instance_valid(n):
			(n as EnemyCharacter).harass(pool.pick_random())

func _on_member_alerted(new_target: Node3D) -> void:
	for n in _alive:
		if is_instance_valid(n):
			(n as EnemyCharacter).alert(new_target)
