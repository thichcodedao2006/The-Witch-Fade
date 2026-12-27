class_name ScorpionVenomSkill
extends ScorpionClawSkill

## SCORP-03 · Phóng độc từ đuôi: hiện vòng báo dưới chân mục tiêu, dựng đuôi spit_time giây rồi bắn cầu độc
## vòng cung vào đúng chỗ đó, để lại vũng độc. Là đòn bầy (Scorpion.begin_volley) mà độc rơi trúng người chơi:
## trói chân (snare_status) rồi ra lệnh cả bầy húc. Bị khựng lúc dựng đuôi: mất đòn.
## EnemyAttack: windup = 0 (gồng nằm trong skill), recover >= anim "spit" (0,86 s).

const VENOM_COLOR := Color(0.65, 0.3, 1.0)

@export var marker_scene: PackedScene
@export var orb_scene: PackedScene
@export var puddle_scene: PackedScene
@export var poison_status: StatusData
@export var snare_status: StatusData
## Giây từ lúc hiện vòng báo tới lúc độc rời đuôi (khớp khung đâm của anim "spit").
@export var spit_time := 0.5
@export var flight_time := 0.45
@export_flags_3d_physics var ground_mask := 1

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var e := caster as Scorpion
	if e == null:
		push_warning("%s: người dùng không phải Scorpion" % data.id)
		return
	var victim := e.target
	var volley := e.begin_volley()
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var land := _ground_at(target)
	var marker := marker_scene.instantiate() as QueenGroundMarker
	world().add_child(marker)
	marker.circle(land, data.get_area_size(level).x, VENOM_COLOR, spit_time + flight_time)
	_play(e, attack_anim)
	if not await _wait(e, spit_time):
		if is_instance_valid(marker):
			marker.queue_free()
		return
	var origin := get_cast_origin(flat)
	var orb := orb_scene.instantiate() as ThrowArc
	orb.min_flight_time = flight_time
	orb.max_flight_time = flight_time
	add_to_world(orb, origin)
	orb.landed.connect(_on_landed.bind(level, flat, volley, victim))
	orb.launch(origin, land)
	if await _wait(e, e.get_animation_length(attack_anim) - spit_time):
		e.play_anim(e.anim_idle)

func _on_landed(pos: Vector3, level: int, dir: Vector3, volley: bool, victim: Node3D) -> void:
	if not is_instance_valid(caster) or not caster.is_inside_tree():
		return
	var radius := data.get_area_size(level).x
	# Trói trước khi vũng độc gây đòn: trúng đòn xong người chơi bất tử tạm thời, không trói được nữa
	var caught := volley and _snare(victim, pos, radius)
	spawn_entity(puddle_scene, pos, level, dir, func(p: SkillEntity) -> void:
		(p as QueenVenomPuddle).poison_status = poison_status
		QueenFx.use_pool_sprite(p, &"fx_poison_pool", radius))
	Vfx.draw_on_top(Vfx.spawn_once(world(), vfx_frames, &"venom_splash", pos + Vector3.UP * 0.05,
		vfx_pixel_size, Vector2(0, 10)))
	if caught:
		(caster as Scorpion).order_charge(victim)

## false: đã ra khỏi vòng, đang lăn né / bất tử, kháng, hoặc được cutscene bảo vệ.
func _snare(victim: Node3D, pos: Vector3, radius: float) -> bool:
	if not is_instance_valid(victim) or CutsceneDirector.is_player_protected():
		return false
	var hurt := victim.get_node_or_null(^"Direction/HurtArea3D") as HurtArea3D
	if hurt == null or hurt.status == null or hurt.health.is_dead or not hurt.monitorable:
		return false
	var off := victim.global_position - pos
	off.y = 0.0
	if off.length() > radius or hurt.status.resists(snare_status.id):
		return false
	hurt.status.apply(snare_status, caster)
	return hurt.status.has_status(snare_status.id)

func _ground_at(point: Vector3) -> Vector3:
	var from := point + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, ground_mask, [caster.get_rid()])
	var hit := caster.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else point
