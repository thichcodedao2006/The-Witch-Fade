class_name StagRootCreep
extends Node

## Bị động GĐ2 · Rễ lan (creep() của artifact): một tia năng lượng bay vòng cung từ đỉnh đầu boss tới chỗ
## người chơi đứng; ở đó một bụi rễ lớn báo vết nứt tele giây rồi trồi lên (trúng trong 0,2 s đầu), kèm
## side_count bụi nhỏ không gây sát thương quanh đó. Chạy độc lập với đòn boss đang ra.
## WoodStag gọi StagRootCreep.cast(boss, vị_trí) theo nhịp (xem nhóm "Bị động Rễ lan" của WoodStag).

const SKILL_ID := &"MHP-01"

@export var bolt_time := 0.55
@export var bolt_arc_px := 120.0
@export var bolt_hit_scale := 0.7
## Sheet ART-THORNLONG: vẽ ở cỡ rễ sc .6, báo 0,6 s rồi trồi, giữ 1,6 s.
@export var tele := 0.6
@export var hit_window := 0.2
@export var main_scale := 1.333
@export var main_hit_radius := 0.64
@export var power := 4.0
@export var side_count := 2
@export var side_dist := 1.4
@export var side_scale := 1.0

var boss: WoodStag

static func cast(b: WoodStag, at: Vector3) -> StagRootCreep:
	var c := StagRootCreep.new()
	c.boss = b
	b.get_parent().add_child(c)
	c._run(Vector3(at.x, b.global_position.y, at.z))
	return c

func _run(pos: Vector3) -> void:
	var phase := boss.phase
	var px := boss.vfx_pixel_size
	var world := boss.get_parent()
	_bolt(world, phase, px, boss.emit_point(&"crown"), pos)
	StagFx.spawn_pooled(world, "ART-THORNLONG", phase, pos, px * main_scale, randf() < 0.5)
	for i in side_count:
		var a := randf() * TAU
		var p := pos + Vector3(cos(a), 0.0, sin(a)) * boss.m(side_dist)
		var spr := StagFx.spawn_pooled(world, "ART-THORNLONG", phase, p, px * side_scale, randf() < 0.5)
		if spr:
			spr.frame = int(tele * 30.0)   # bụi nhỏ không có vết nứt báo (artifact: rễ không gây sát thương)
	await get_tree().create_timer(tele, false).timeout
	var left := hit_window
	while left > 0.0:
		if not is_instance_valid(boss) or (boss.health and boss.health.is_dead):
			break
		if _blast(pos) > 0:
			break
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	queue_free()

func _blast(center: Vector3) -> int:
	var b := AreaBlast.new()
	b.source = boss
	b.skill_id = SKILL_ID
	b.element = 2
	b.power = power
	b.radius = boss.m(main_hit_radius)
	b.secondary_ratio = 1.0
	b.mask = boss.target_hurt_mask
	b.knockback = 0.0
	b.knockback_origin = boss.global_position
	return b.detonate(boss, Vector3(center.x, boss.global_position.y + WoodStagSkillBase.CHEST, center.z))

## Tia năng lượng (MHV.bolt) như Giậm Rễ Gai, tới nơi nháy ART-HIT.
func _bolt(world: Node, phase: int, px: float, from: Vector3, to: Vector3) -> void:
	var orb := StagFx.make("ART-BOLTORB", phase, px)
	if orb == null:
		return
	orb.no_depth_test = true
	orb.render_priority = 1
	world.add_child(orb)
	var end := to + Vector3.UP * px * 1.2 * 6.0
	var arc_h := px * 1.2 * bolt_arc_px
	orb.global_position = from
	orb.play(&"play")
	StagSeedTrail.follow(world, orb, phase, px)
	var tw := orb.create_tween()
	tw.tween_method(func(u: float) -> void:
		orb.global_position = from.lerp(end, u) + Vector3.UP * sin(PI * u) * arc_h, 0.0, 1.0, bolt_time)
	tw.tween_callback(func() -> void:
		var hit := StagFx.spawn_pooled(world, "ART-HIT", phase, end, px * bolt_hit_scale, randf() < 0.5)
		if hit:
			hit.no_depth_test = true
			hit.render_priority = 1
		orb.queue_free())
