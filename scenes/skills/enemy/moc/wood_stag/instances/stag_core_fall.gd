class_name StagCoreFall
extends Node

## Bị động GĐ3 · Lõi Hắc Tinh (core() của artifact): ngọc ngực nổ sáng nhỏ (ART-BURSTE ở đỉnh đầu), mưa sao
## (ART-STARFALL) rơi quanh người chơi, và fall_count gai cổ thụ rơi ngẫu nhiên trong fall_spread m quanh
## người chơi (cách nhau fall_stagger giây). Mỗi gai: vòng báo fall_radius tô dần trong fall_tele giây, gai
## (ART-FALLSPIKE) rơi từ trên cao xuống trong fall_drop giây, chạm đất thì rung nhẹ + SLAM nhỏ, ai trong
## hit_radius nhận power + Độc; gai cắm đó tới fall_hold rồi mờ hết trong fall_fade giây.
## Chạy độc lập với đòn boss đang ra. WoodStag gọi StagCoreFall.cast(boss, vị_trí) theo nhịp
## (nhóm "Bị động Lõi Hắc Tinh" của WoodStag).

const SKILL_ID := &"MHP-02"
const POISON := preload("res://resources/combat/status/poison.tres")
const TELE_COLOR := Color("#C24BA0")

@export var fall_count := 3
@export var fall_spread := 1.4
@export var fall_stagger := 0.12
@export var fall_tele := 0.9
@export var fall_drop := 0.18
@export var fall_radius := 0.55
@export var hit_radius := 0.6
@export var power := 6.0
@export var fall_height_px := 300.0
## Gai cắm xuống đất chừng này px (texture) để trông như đâm vào sàn.
@export var sink_px := 10.0
@export var fall_hold := 1.5
@export var fall_fade := 0.5
## ART-BURSTE vẽ ở sc .9 (artifact: BURST sc .35); ART-SLAM* ~.3 (artifact: SLAM sc .22).
@export var burst_scale := 0.389
@export var slam_scale := 0.733
@export var star_scale := 1.0

var boss: WoodStag
var _left := 0

static func cast(b: WoodStag, at: Vector3) -> StagCoreFall:
	var c := StagCoreFall.new()
	c.boss = b
	b.get_parent().add_child(c)
	c._run(Vector3(at.x, b.global_position.y, at.z))
	return c

func _run(center: Vector3) -> void:
	var world := boss.get_parent()
	var phase := boss.phase
	var px := boss.vfx_pixel_size
	var be := StagFx.spawn(world, "ART-BURSTE", phase, boss.emit_point(&"crown"), px * burst_scale)
	if be:
		be.no_depth_test = true
		be.render_priority = 1
	var star := StagFx.spawn(world, "ART-STARFALL", 2, center, px * star_scale, randf() < 0.5)
	if star:
		star.no_depth_test = true
		star.render_priority = 1
	_left = fall_count
	for i in fall_count:
		var a := randf() * TAU
		var r := randf() * boss.m(fall_spread)
		var pos := center + Vector3(cos(a), 0.0, sin(a)) * r
		_fall(world, phase, px, pos, i * fall_stagger).finished.connect(func() -> void:
			_left -= 1
			if _left <= 0:
				queue_free())

## Một gai rơi; trả Tween chạy hết vòng đời của gai (kết thúc = gai đã mờ hết).
func _fall(world: Node, phase: int, px: float, pos: Vector3, delay: float) -> Tween:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		var mk := StagMarker.new()
		world.add_child(mk)
		mk.circle(pos, boss.m(fall_radius) if is_instance_valid(boss) else fall_radius, TELE_COLOR, fall_tele + fall_drop))
	tw.tween_interval(fall_tele)
	var spike := StagFx.make("ART-FALLSPIKE", 2, px)
	if spike == null:
		return tw
	# điểm neo của sheet = đáy gai (phía trên); đẩy lên để mũi gai cắm vào sàn sink_px.
	var off := StagFx.meta(StagFx.code("ART-FALLSPIKE", 2))
	var below: float = float(off.get("h", 95)) - float(off.get("pivot", [0, 11])[1])
	var rest := pos + Vector3.UP * (below - sink_px) * px
	var top := rest + Vector3.UP * fall_height_px * 1.2 * px
	tw.tween_callback(func() -> void:
		world.add_child(spike)
		spike.global_position = top
		spike.play(&"play"))
	tw.tween_property(spike, "global_position", rest, fall_drop)
	tw.tween_callback(func() -> void: _impact(world, phase, px, pos))
	tw.tween_interval(maxf(fall_hold - fall_tele - fall_drop, 0.0))
	tw.tween_property(spike, "modulate:a", 0.0, fall_fade)
	tw.tween_callback(spike.queue_free)
	return tw

func _impact(world: Node, phase: int, px: float, pos: Vector3) -> void:
	if not is_instance_valid(boss):
		return
	ScreenFX.shake(1.5)
	StagFx.spawn_ground_pooled(world, "ART-SLAMG", phase, pos, px * slam_scale)
	StagFx.spawn_pooled(world, "ART-SLAMA", phase, pos, px * slam_scale)
	if boss.health and boss.health.is_dead:
		return
	var b := AreaBlast.new()
	b.source = boss
	b.skill_id = SKILL_ID
	b.element = 2
	b.power = power
	b.radius = boss.m(hit_radius)
	b.secondary_ratio = 1.0
	b.mask = boss.target_hurt_mask
	b.knockback = 0.0
	b.knockback_origin = boss.global_position
	var st: Array[StatusData] = [POISON]
	b.statuses = st
	b.detonate(boss, Vector3(pos.x, boss.global_position.y + WoodStagSkillBase.CHEST, pos.z))
