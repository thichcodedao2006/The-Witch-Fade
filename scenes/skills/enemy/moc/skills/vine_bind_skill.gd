class_name VineSnareSkill
extends SkillInstance

## VINE-02 · Quấn chân của Dây leo ký sinh: vòng cảnh báo dưới chân mục tiêu, telegraph_time giây sau
## dây trồi lên quấn: ai còn đứng trong vòng thì trúng đòn nhẹ + làm chậm (snare_scene: MeleeHit có
## statuses_on_hit = vine_snare.tres, 2 s). Né ra khỏi vòng là thoát.
## Vòng = bán kính SkillData.area_size.x; ảnh telegraph (64 px) được co giãn khớp bán kính.
## Trúng: trói chân root_time giây (BaseCharacter.lock_movement: không đi, không lướt, không dùng skill),
## sau đó còn bị chậm tới hết snare_status.duration.
## VINE-02 "bind" bám chân mục tiêu (VFX của hiệu ứng vine_snare) + "slow" bám chân trong slow_time giây.
## Mục tiêu không có StatusComponent (Player hiện tại chưa có): tự áp modifier của snare_status vào
## StatsComponent của mục tiêu trong snare_status.duration giây và tự gắn ảnh "bind".

@export var snare_scene: PackedScene
## Hiệu ứng làm chậm (vine_snare.tres). Dùng cho đường dự phòng khi mục tiêu không có StatusComponent.
@export var snare_status: StatusData
@export var vfx_frames: SpriteFrames
@export var telegraph_anim: StringName = &"telegraph"
@export var slow_anim: StringName = &"slow"
## Chiều ngang ảnh telegraph (pixel), để tính pixel_size khớp bán kính vòng.
@export var telegraph_width_px := 64.0
@export var telegraph_time := 0.7
@export var vfx_pixel_size := 0.03125
## Trói chân (đứng im hẳn) bao lâu sau khi bị quấn. 0 = chỉ làm chậm.
@export var root_time := 1.0
## Ảnh "slow" bám chân mục tiêu bao lâu (bằng thời gian hiệu ứng làm chậm).
@export var slow_time := 2.5
## Tâm vùng đánh cao chừng này so với mặt đất.
@export var hit_height := 0.5

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var center := target
	var t: Variant = caster.get(&"target")
	if t is Node3D and is_instance_valid(t):
		center = (t as Node3D).global_position        # bám vị trí mới nhất lúc ra đòn
	var r := maxf(data.get_area_size(level).x, 0.5)
	var px := r * 2.0 / maxf(telegraph_width_px, 1.0)
	var tele: AnimatedSprite3D = null
	if vfx_frames and telegraph_anim != &"":
		tele = Vfx.spawn(world(), vfx_frames, telegraph_anim, center + Vector3.UP * 0.03, px, Vector2(0, 1))
	await get_tree().create_timer(telegraph_time, false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if not _caster_alive():
		return
	var e := spawn_entity(snare_scene, center + Vector3.UP * hit_height, level, dir)
	if e:
		var area := e.get_node_or_null("HitArea3D") as HitArea3D
		if area:
			area.hitted.connect(_on_snared)

func _on_snared(hurt_area: Area3D) -> void:
	if not is_instance_valid(hurt_area):
		return
	var who := hurt_area.owner as Node3D
	if who == null:
		return
	if root_time > 0.0 and who.has_method(&"lock_movement"):
		who.call(&"lock_movement", root_time)
	if who.get_node_or_null(^"StatusComponent") == null and snare_status:
		_apply_without_status_component(who)
	if vfx_frames and slow_anim != &"":
		_attach_sprite(who, vfx_frames, slow_anim, Vector2(0, 1), slow_time)

## Đường dự phòng: modifier của snare_status vào StatsComponent (tự hết sau duration) + ảnh "bind" bám chân.
func _apply_without_status_component(who: Node3D) -> void:
	var source := StringName("status:%s" % snare_status.id)
	var stats := who.get_node_or_null(^"StatsComponent") as StatsComponent
	if stats:
		stats.remove_by_source(source)                 # quấn lại thì làm mới thời gian
		for m in snare_status.modifiers:
			if m:
				stats.add_modifier(m.stat, m.op, m.value, source, snare_status.duration, m.stack_group)
	if snare_status.vfx_frames and snare_status.vfx_animation != &"":
		var bind_time := root_time if root_time > 0.0 else snare_status.duration
		_attach_sprite(who, snare_status.vfx_frames, snare_status.vfx_animation, snare_status.vfx_offset,
			bind_time, snare_status.vfx_pixel_size)

## Ảnh lặp bám chân mục tiêu trong seconds giây, vẽ đè lên thân mục tiêu.
func _attach_sprite(who: Node3D, frames: SpriteFrames, anim: StringName, offset: Vector2, seconds: float,
		px := -1.0) -> void:
	var s := Vfx.make_sprite(frames, anim, px if px > 0.0 else vfx_pixel_size, offset)
	s.sorting_offset = 0.1
	s.no_depth_test = true
	who.add_child(s)
	s.position = Vector3.UP * 0.03
	s.play(anim)
	get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free())

func _caster_alive() -> bool:
	if not is_instance_valid(caster):
		return false
	var hp := caster.get_node_or_null(^"HealthComponent") as HealthComponent
	return hp == null or not hp.is_dead
