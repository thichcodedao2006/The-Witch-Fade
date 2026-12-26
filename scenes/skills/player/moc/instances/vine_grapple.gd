# res://scenes/skills/player/moc/instances/vine_grapple.gd
class_name VineGrapple
extends SkillEntity

## MOC-01 Dây leo đu. Dây phóng từ tay trái, khớp các anim grapple_* (16 fps) của người chơi:
##   vung tay, lá tụ về bàn tay → vòng dây mở ra ở tay, phóng dây: quái bị dây quét qua nhận sát thương + hiệu ứng, dây xuyên tiếp
##   → bám vật đu được: kéo người chơi bay tới, tung cước, nổ lá gây sát thương + Choáng quanh chỗ đá
##   → không bám được gì: thu dây về, không có gì thêm.
## Vật đu được: mọi vật cứng có mặt dựng đứng thuộc grapple_mask (cây, đá, tường, thùng…).
## Quái và mọi nhân vật không phải vật đu: dây xuyên qua. Vật thuộc nhóm no_grapple_group (tường vô hình
## chặn mép bản đồ) thì chặn dây nhưng không bám được.

## Vị trí bàn tay trái trong ô sprite 160 × 160: 7 khung của grapple_throw (0–6), rồi lúc bay (7).
const HAND := {
	"down": [Vector2(105, 92), Vector2(102, 53), Vector2(109, 75), Vector2(84, 107), Vector2(83, 109), Vector2(90, 101), Vector2(92, 96), Vector2(89, 97)],
	"down_right": [Vector2(99, 81), Vector2(72, 49), Vector2(113, 60), Vector2(119, 97), Vector2(119, 99), Vector2(114, 90), Vector2(108, 86), Vector2(122, 85)],
	"right": [Vector2(83, 76), Vector2(47, 59), Vector2(98, 48), Vector2(130, 75), Vector2(132, 78), Vector2(119, 73), Vector2(107, 73), Vector2(131, 63)],
	"up_right": [Vector2(65, 79), Vector2(41, 76), Vector2(72, 46), Vector2(112, 56), Vector2(115, 57), Vector2(100, 59), Vector2(91, 64), Vector2(110, 44)],
	"up": [Vector2(55, 89), Vector2(58, 90), Vector2(51, 55), Vector2(76, 49), Vector2(77, 49), Vector2(70, 56), Vector2(68, 64), Vector2(71, 39)],
	"up_left": [Vector2(61, 99), Vector2(88, 94), Vector2(47, 70), Vector2(41, 59), Vector2(41, 59), Vector2(46, 67), Vector2(52, 74), Vector2(38, 51)],
	"left": [Vector2(77, 104), Vector2(113, 84), Vector2(62, 82), Vector2(30, 81), Vector2(28, 81), Vector2(41, 84), Vector2(53, 87), Vector2(29, 73)],
	"down_left": [Vector2(95, 101), Vector2(119, 67), Vector2(88, 84), Vector2(48, 100), Vector2(45, 102), Vector2(60, 98), Vector2(69, 96), Vector2(50, 92)],
}
const HAND_FLY := 7
## Vị trí bàn chân đá trong ô sprite, khung trúng của grapple_kick (khung 3).
const FOOT := {
	"down": Vector2(73, 99), "down_right": Vector2(115, 93), "right": Vector2(136, 71),
	"up_right": Vector2(125, 47), "up": Vector2(87, 35), "up_left": Vector2(45, 42),
	"left": Vector2(24, 63), "down_left": Vector2(35, 87),
}
const FRAME := 1.0 / 16.0                     # một khung của các anim grapple_throw / launch / kick
const THROW_RELEASE_FRAME := 3
const KICK_IMPACT_FRAME := 3
## Mặt nghiêng hơn mức này (normal.y) là mặt đất, không phải mặt để bám.
const MAX_GRAPPLE_NORMAL_Y := 0.5
const MAX_PASS_THROUGH := 8                   # số nhân vật tối đa tia dò bỏ qua

@export_group("Bám vật")
## world (1) + object (32).
@export_flags_3d_physics var grapple_mask := 33
@export var no_grapple_group: StringName = &"no_grapple"
## Dễ trúng hơn với thân cây nhỏ: dò thêm hai tia lệch sang hai bên chừng này mét. 0 = chỉ một tia.
@export var aim_assist := 0.35
## Lớp va chạm bỏ qua khi bay để không vướng thân quái. 8 = layer 4 "enemy".
@export_flags_3d_physics var pass_through_mask := 8

@export_group("Nhịp (giây)")
@export var extend_time := 0.12
## Dây căng ở cuối tầm trước khi kéo hoặc thu về.
@export var hold_time := 0.06
@export var retract_time := 0.12
## Khựng ở khung trúng của cú đá.
@export var kick_hold := 0.11
## Khóa di chuyển sau cú đá, để anim đáp đất và đứng dậy chạy hết (7 khung).
@export var kick_recover := 0.44
## true: từ lúc đá trúng, bấm lộn là hủy phần còn lại của cú đá.
@export var dash_cancel_kick := true

@export_group("Animation người chơi")
@export var anim_throw: StringName = &"grapple_throw"
@export var anim_launch: StringName = &"grapple_launch"
@export var anim_fly: StringName = &"grapple_fly"
@export var anim_kick: StringName = &"grapple_kick"

@export_group("Hình dây")
## MOC-01_vine_sheet.png, lấy một đoạn dây căng rồi nối các đoạn lại cho đủ dài.
@export var rope_texture: Texture2D
@export var rope_region := Rect2(52, 146, 128, 28)
@export var rope_pixel_size := 0.02
## Chiều cao vùng va chạm của dây (mét), đủ bao thân quái và quái bay thấp.
@export var hit_height := 1.6

@export_group("Hiệu ứng")
## Lóe sáng ở tay lúc dây bung ra.
@export var cast_effect: PackedScene
## Quái trúng dây, và chỗ dây bám vào vật.
@export var hit_effect: PackedScene
## Lá nổ ở chỗ đá.
@export var kick_effect: PackedScene
## Lá rụng dọc đường khi dây tan. Để trống: không có.
@export var leaf_texture: Texture2D
@export var hitstop_time := 0.06
@export var shake_strength := 0.3
@export var shake_time := 0.18

@onready var _pivot: Node3D = $Pivot
@onready var _area: HitArea3D = $Pivot/HitArea3D
@onready var _shape: CollisionShape3D = $Pivot/HitArea3D/CollisionShape3D
@onready var _rope: Node3D = $Rope
## Lá tụ ở tay lúc vung, và vòng dây ở tay lúc dây đang ra.
@onready var _gather: AnimatedSprite3D = $Gather
@onready var _ring: AnimatedSprite3D = $Ring

## LineSkill gán: sổ trúng dùng chung của lần thi triển.
var hit_registry: Dictionary = {}

var _d: GrappleSkillData
var _box := BoxShape3D.new()
var _reach := 0.0                             # tầm thật của lần này: tới vật bám / vật cản, hoặc hết tầm
var _end := Vector3.ZERO                      # đầu dây khi vươn hết
var _grappled := false
var _tip := 0.0                               # 0 = ở tay, 1 = ở _end
var _hand_index := 0                          # cột trong HAND
var _ring_scale := 1.0
var _show_rope := false
var _tiles: Array[Sprite3D] = []
var _old_mask := -1                           # collision_mask trước khi bay; -1 = không đang bay
var _locked := false


func _ready() -> void:
	_d = data as GrappleSkillData
	if _d == null or caster == null:
		push_warning("VineGrapple: skill '%s' cần GrappleSkillData" % (data.id if data else &""))
		queue_free()
		return
	caster.lock_movement(3.0)                 # giới hạn an toàn; mở khóa ở _finish() hoặc _exit_tree()
	_locked = true
	AudioManager.play_at(&"player_vine_whip", caster.global_position)

	_shape.shape = _box
	_set_hit_length(0.0)
	setup_hit_area(_area, data.get_power(level), _d.vine_statuses)
	_run()


func _exit_tree() -> void:
	_release_caster()                         # bị gỡ giữa chừng (đổi map…): không để người chơi kẹt


func _process(_delta: float) -> void:
	_draw_rope()


func _run() -> void:
	await _summon()                           # chờ tay vung tới khung phóng
	if not _can_continue():
		return
	_aim_vine()
	_show_rope = true
	_open_ring()
	await _extend()
	if not _can_continue():
		return
	_hand_index = 5
	if not _grappled:
		await wait(hold_time)
		if not _can_continue():
			return
		_hand_index = 6
		await _retract()
		_finish()
		return

	_spawn_fx(hit_effect, _end)
	await wait(hold_time)
	if not _can_continue():
		return
	await _fly()
	if not _can_continue():
		return
	await _kick()
	_finish()

# =================== Triệu hồi ở tay ===================

## Lá tụ về bàn tay trái trong lúc vung tay (animation "cast" chạy ngược).
func _summon() -> void:
	var length := THROW_RELEASE_FRAME * FRAME
	_gather.visible = true
	_gather.play_backwards(_gather.animation)
	_gather.speed_scale = anim_length(_gather, _gather.animation) / length
	var t := 0.0
	while t < length:
		_hand_index = mini(int(t / FRAME), THROW_RELEASE_FRAME - 1)
		await get_tree().physics_frame
		if not _can_continue():
			return
		t += get_physics_process_delta_time()
	_hand_index = THROW_RELEASE_FRAME
	_gather.visible = false


## Lóe sáng ở tay và mở vòng dây, dây chui ra từ giữa vòng.
func _open_ring() -> void:
	var fx := _spawn_fx(cast_effect, _hand_point())
	if fx:
		# Chỉ chớp nhanh rồi tắt (hạt lá vẫn bay tiếp), không che người lúc bắt đầu bay.
		for f: AnimatedSprite3D in fx.find_children("*", "AnimatedSprite3D", true, false):
			f.speed_scale = 2.0
			f.animation_finished.connect(f.hide)
	_ring.play()
	_ring_scale = 0.3
	create_tween().tween_property(self, ^"_ring_scale", 1.0, 0.09) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# =================== Phóng dây ===================

## Xác định đầu dây: vật đu được gần nhất trên đường ngắm, vật cản, hoặc hết tầm.
func _aim_vine() -> void:
	var from := caster.global_position
	from.y = spawn_position.y
	# area_size.x tính từ điểm phóng (như vùng chỉ báo), còn tia dò bắt đầu từ giữa người.
	var ahead := Vector2(spawn_position.x - from.x, spawn_position.z - from.z).length()
	_reach = ahead + area_size().x
	var hit := _find_surface(from)
	if not hit.is_empty():
		_reach = maxf((hit.position - from).dot(aim_dir), 0.0)
		_grappled = _is_grapple_point(hit)
	_end = from + aim_dir * _reach
	Orient.face_ground(_pivot, aim_dir)
	_pivot.global_position = from


## Tia giữa trước; trượt mới dò hai tia lệch bên và lấy tia chạm gần nhất.
func _find_surface(from: Vector3) -> Dictionary:
	var best := _ray(from)
	if not best.is_empty() or aim_assist <= 0.0:
		return best
	var side := aim_dir.cross(Vector3.UP) * aim_assist
	for s: Vector3 in [side, -side]:
		var hit := _ray(from + s)
		# Tia lệch chỉ để dễ bám hơn, không để một góc tường sượt qua chặn mất dây.
		if hit.is_empty() or not _is_grapple_point(hit):
			continue
		if best.is_empty() or (hit.position - from).dot(aim_dir) < (best.position - from).dot(aim_dir):
			best = hit
	return best


func _ray(from: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + aim_dir * _reach, grapple_mask)
	var skip: Array[RID] = [caster.get_rid()]
	var space := get_world_3d().direct_space_state
	for i in MAX_PASS_THROUGH:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not hit.collider is CharacterBody3D:
			return hit
		skip.append(hit.rid)                  # quái, NPC, cú: không phải vật đu, dây xuyên qua
	return {}


func _is_grapple_point(hit: Dictionary) -> bool:
	if (hit.normal as Vector3).y >= MAX_GRAPPLE_NORMAL_Y:
		return false                          # mặt đất dốc lên
	var body := hit.collider as Node
	if body and body.is_in_group(no_grapple_group):
		return false
	# Chỗ đáp phải đứng được (không bay ra nước hay vực).
	var player := caster as PlayerCharacter
	var travel := _travel_to(hit.position)
	return player == null or travel < 0.1 \
		or player._has_safe_ground_at(caster.global_position + aim_dir * travel)


## Quãng bay để dừng cách điểm bám stop_distance mét.
func _travel_to(point: Vector3) -> float:
	return maxf((point - caster.global_position).dot(aim_dir) - _d.stop_distance, 0.0)


func _extend() -> void:
	var t := 0.0
	while t < extend_time:
		t += get_physics_process_delta_time()
		_tip = minf(t / maxf(extend_time, 0.01), 1.0)
		_hand_index = 3 if _tip < 0.5 else 4
		_set_hit_length(_tip * _reach)
		await get_tree().physics_frame        # chờ engine cập nhật vùng chồng lên
		if not _can_continue():
			return
		_hit_new_targets()
	_tip = 1.0
	await get_tree().physics_frame
	if _can_continue():
		_hit_new_targets()


func _retract() -> void:
	var t := 0.0
	while t < retract_time:
		t += get_physics_process_delta_time()
		_tip = maxf(1.0 - t / maxf(retract_time, 0.01), 0.0)
		await get_tree().physics_frame
		if not _can_continue():
			return


## Vùng va chạm từ người dùng, dài length mét về phía +X của Pivot.
func _set_hit_length(length: float) -> void:
	length = maxf(length, 0.05)
	_box.size = Vector3(length, hit_height, maxf(area_size().y, 0.1))
	_shape.position = Vector3(length * 0.5, 0.0, 0.0)


func _hit_new_targets() -> void:
	var hit_any := false
	for a in _area.get_overlapping_areas():
		if hit_registry.has(a):
			continue
		hit_registry[a] = true
		if not _area.hit(a):
			continue
		hit_any = true
		AudioManager.play_at(&"MOC-01_hit", a.global_position)
		_spawn_fx(hit_effect, a.global_position + Vector3.UP * 0.8)
	if hit_any and hitstop_time > 0.0:
		ScreenFX.hitstop(hitstop_time)

# =================== Bay ===================

## Kéo người chơi thẳng tới vật bám. Bất tử và đi xuyên thân quái trong lúc bay.
func _fly() -> void:
	var dist := _travel_to(_end)
	var duration := maxf(dist / maxf(_d.fly_speed, 1.0), _d.min_fly_time if dist > 0.1 else 0.0)
	var player := caster as PlayerCharacter
	if player:
		player.start_invulnerable(duration + kick_hold + 0.1, false)
	_old_mask = caster.collision_mask
	caster.collision_mask = _old_mask & ~pass_through_mask
	caster.gravity_enabled = false
	caster.velocity = Vector3.ZERO

	var t := 0.0
	var moved := 0.0
	while t < duration:
		await get_tree().physics_frame
		if not _can_continue():
			return
		if caster.current_animation != String(anim_throw):
			_hand_index = HAND_FLY            # người đã sang tư thế bay thì dây mới theo tay lúc bay
		t += get_physics_process_delta_time()
		var u := minf(t / duration, 1.0)
		# Bắt đầu hơi chậm rồi nhanh dần, như bị giật đi.
		var goal := dist * (0.55 * u + 0.45 * u * u)
		var blocked := _move(aim_dir * (goal - moved))
		moved = goal
		_pose_flight(u)
		if blocked:
			break                             # vướng vật thấp giữa đường: đá luôn tại đó
	_stop_flying()


## Khớp hình theo tiến độ bay: giật khỏi đất → bay → co gối, vung chân.
func _pose_flight(u: float) -> void:
	if u < 0.25:
		_pose(anim_launch, FRAME * (1.0 if u < 0.12 else 2.0))
	elif u < 0.72:
		_pose(anim_fly, (u - 0.25) * 0.4)
	else:
		if _show_rope:
			_drop_rope()
		_pose(anim_kick, FRAME * (1.0 if u < 0.86 else 2.0))


## Giữ anim của người chơi ở đúng thời điểm time (giây). Anim vừa đổi thì có hiệu lực từ frame sau.
func _pose(anim: StringName, time: float) -> void:
	caster.change_animation(String(anim))
	if caster.current_animation == String(anim):
		caster.anim_player.seek(time + 0.005, true)


## Đi một bước. Gặp dốc thì trượt theo, gặp mặt dựng đứng thì dừng. true = bị chặn.
func _move(motion: Vector3) -> bool:
	for i in 2:
		var col := caster.move_and_collide(motion)
		if col == null:
			return false
		if col.get_normal().y <= 0.7:
			return true
		motion = col.get_remainder().slide(col.get_normal())
	return false


func _stop_flying() -> void:
	if _old_mask < 0 or not is_instance_valid(caster):
		return
	caster.collision_mask = _old_mask
	caster.gravity_enabled = true
	_old_mask = -1

# =================== Tung cước ===================

func _kick() -> void:
	if _show_rope:
		_drop_rope()
	var foot := _sprite_point(FOOT.get(caster.direction, Vector2(80, 80)))
	_spawn_fx(kick_effect, foot)
	shake_camera(shake_strength, shake_time)

	var blast := AreaBlast.new()
	blast.source = caster
	blast.skill_id = data.id
	blast.element = data.element
	blast.power = _d.get_kick_power(level)
	blast.radius = _d.get_kick_radius(level)
	blast.secondary_ratio = 1.0               # mọi quái trong vùng nhận đủ sát thương
	blast.mask = caster.target_hurt_mask
	blast.statuses = _d.kick_statuses
	blast.can_trigger_reaction = true
	var center := caster.global_position + aim_dir * _d.stop_distance + Vector3.UP * 0.5
	if blast.detonate(caster, center) > 0:
		AudioManager.play_at(&"MOC-01_hit", center)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)

	var t := 0.0
	var landing := false
	while t < kick_hold + kick_recover:
		if t < kick_hold:                     # khựng ở khung trúng
			_pose(anim_kick, FRAME * KICK_IMPACT_FRAME)
		elif not landing:                     # phần đáp đất, đứng dậy tự chạy tiếp
			landing = true
			_pose(anim_kick, FRAME * (KICK_IMPACT_FRAME + 1))
		await get_tree().physics_frame
		if not _can_continue():
			return
		if _try_dash_cancel():
			_finish()
			return
		t += get_physics_process_delta_time()


## Đá trúng rồi thì bấm lộn được ngay, bỏ phần đáp đất còn lại. Hồi chiêu lộn, thể lực kiểm tra như thường.
func _try_dash_cancel() -> bool:
	var player := caster as PlayerCharacter
	if player == null or not dash_cancel_kick:
		return false
	var cast := player.fsm.current_state as PlayerState
	return cast != null and cast.control_dash(true)

# =================== Kết thúc / bị ngắt ===================

## Còn làm tiếp được không. Bị đánh, chết, cutscene… (rời state Cast) thì dọn dẹp và tự xóa.
func _can_continue() -> bool:
	if is_queued_for_deletion() or not still_valid():
		return false
	var player := caster as PlayerCharacter
	if player and player.fsm.get_pending_state() != player.fsm.states.get("cast"):
		_finish()
		return false
	return true


func _finish() -> void:
	if is_queued_for_deletion():
		return
	_release_caster()
	queue_free()


func _release_caster() -> void:
	_stop_flying()
	if _locked and is_instance_valid(caster):
		caster.unlock_movement()
	_locked = false

# =================== Hình ảnh ===================

func _spawn_fx(scene: PackedScene, pos: Vector3) -> Node3D:
	if scene == null:
		return null
	var fx := scene.instantiate() as Node3D
	Vfx.draw_on_top(fx)
	get_parent().add_child(fx)
	fx.global_position = pos
	return fx


## Đổi pixel trong ô sprite 160 × 160 của người chơi thành điểm trong thế giới (sprite luôn quay về camera).
func _sprite_point(px: Vector2) -> Vector3:
	var spr := caster.sprite
	var cam := get_viewport().get_camera_3d()
	var origin := spr.get_global_transform_interpolated().origin if spr.is_inside_tree() else caster.global_position
	if cam == null:
		return origin + Vector3.UP
	var half := SkillInstance.SPRITE_CELL * 0.5
	var right := (px.x - half + spr.offset.x) * spr.pixel_size
	var up := (half - px.y + spr.offset.y) * spr.pixel_size
	var cb := cam.global_basis.orthonormalized()
	return origin + cb.x * right + cb.y * up


## Dây tan: ẩn đi, rải ít lá dọc đường.
func _drop_rope() -> void:
	_show_rope = false
	if leaf_texture == null:
		return
	var hand := _hand_point()
	for i in 4:
		Vfx.burst(get_parent(), leaf_texture, hand.lerp(_end, (i + 0.5) / 4.0), 3, 1.6, 0.5, 0.3)


func _hand_point() -> Vector3:
	var row: Array = HAND.get(caster.direction, HAND["down"])
	return _sprite_point(row[_hand_index])


## Nối các đoạn dây từ tay tới đầu dây, mặt hình quay về camera.
func _draw_rope() -> void:
	var cam := get_viewport().get_camera_3d()
	_ring.visible = false
	if _gather.visible and is_instance_valid(caster):
		_gather.global_position = _hand_point()
	_rope.visible = _show_rope and cam != null and rope_texture != null and is_instance_valid(caster)
	if not _rope.visible:
		return
	var hand := _hand_point()
	var to := hand.lerp(_end, _tip) - hand
	_draw_ring(cam, hand, _end - hand)
	var length := to.length()
	if length < 0.05:
		_rope.visible = false
		return
	var x := to / length
	var to_cam := (cam.global_position - hand).normalized()
	var z := to_cam - x * to_cam.dot(x)
	if z.length() < 0.01:
		_rope.visible = false
		return
	z = z.normalized()
	_rope.global_transform = Transform3D(Basis(x, z.cross(x), z), hand + to_cam * 0.1)

	var tile := rope_region.size.x * rope_pixel_size
	var count := ceili(length / tile)
	while _tiles.size() < count:
		_tiles.append(_make_tile(_tiles.size() * tile))
	for i in _tiles.size():
		var left := clampf(length - i * tile, 0.0, tile)
		_tiles[i].visible = left > 0.0
		var region := rope_region
		region.size.x = maxf(roundf(left / rope_pixel_size), 1.0)
		_tiles[i].region_rect = region


## Vòng dây quanh bàn tay, mặt vòng quay theo hướng dây.
func _draw_ring(cam: Camera3D, hand: Vector3, to_end: Vector3) -> void:
	var z := cam.global_basis.z.normalized()
	var y := to_end - z * to_end.dot(z)       # hướng dây trên màn hình
	if y.length() < 0.01:
		return
	y = y.normalized()
	_ring.visible = true
	_ring.global_transform = Transform3D(Basis(y.cross(z), y, z).scaled(Vector3.ONE * _ring_scale), hand)


func _make_tile(at: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = rope_texture
	s.region_enabled = true
	s.region_rect = rope_region
	s.centered = false
	s.offset = Vector2(0.0, -rope_region.size.y * 0.5)
	s.pixel_size = rope_pixel_size
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.position.x = at
	_rope.add_child(s)
	return s
