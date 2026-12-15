class_name WolfBiteSkill
extends EnemyMeleeSkill

## WOLF-01 · Cắn liên tiếp của Sói rừng: bite_count cú cắn, mỗi cú nhích tới một chút, rồi nhảy lùi
## ra xa (anim retreat) để chuẩn bị vồ lại (Enemy_Design: "cắn liên tiếp và có thể lùi ra xa trước khi
## lao vào lần nữa").
## Vùng đánh: hit_scene (MeleeHit) như EnemyMeleeSkill. VFX: vết cào chữ X màu máu (WOLF-04 claw)
## tại vùng đánh, luôn vẽ đè lên trên.
## EnemyAttack: windup = gồng trước cú đầu; recover >= bite_count × bite_interval + retreat_time + 0.2.

@export_group("Cắn liên tiếp")
@export var bite_count := 2
## Khoảng giữa hai cú cắn (giây).
@export var bite_interval := 0.32
## Mỗi cú cắn nhích tới chừng này mét (dừng sớm nếu đã sát mục tiêu).
@export var bite_step := 0.5
@export var bite_anim := "bite"
## Hiệu ứng thêm khi cú cắn trúng (cùng vfx_frames). Trống = chỉ có vết cào chữ X.
@export var hit_vfx_anim: StringName = &""
@export var claw_scale := 1.0
## Dừng hình (giây thật) khi cắn trúng. 0 = tắt.
@export var hit_stop := 0.04

@export_group("Nhảy lùi")
## Lùi sau khi cắn xong. 0 = không lùi.
@export var retreat_distance := 3.2
@export var retreat_time := 0.45
@export var retreat_anim := "retreat"

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var wolf := caster as Wolf
	if wolf == null:
		super._execute(level, dir, _target)
		return
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = wolf.forward()
	for i in bite_count:
		if i > 0:
			flat = _aim(wolf, flat)          # cú sau bám theo mục tiêu một chút
			wolf.face_direction(flat)
			wolf.play_anim(bite_anim)
			wolf.replay_animation()
		if not await _lunge(wolf, flat):
			return
		_bite(wolf, level, flat)
		if not await _wait(wolf, bite_interval):
			return
	if retreat_distance > 0.0:
		await _retreat(wolf, flat)

## Một cú cắn: vùng đánh + hàm răng trước mõm. Trúng thì thêm vết cào + dừng hình.
func _bite(wolf: Wolf, level: int, flat: Vector3) -> void:
	var pos := wolf.global_position + flat * reach + Vector3.UP * hit_height
	var e := spawn_entity(hit_scene, pos, level, flat)
	if vfx_frames and vfx_anim != &"":
		# Vết cào chữ X màu máu (WOLF-04 "claw"), lật ngẫu nhiên để hai cú liền nhau trông khác nhau
		var s := Vfx.spawn_once(world(), vfx_frames, vfx_anim, pos, vfx_pixel_size)
		s.flip_h = randf() < 0.5
		s.scale = Vector3.ONE * claw_scale
		Vfx.draw_on_top(s)
	if e:
		var area := e.get_node_or_null("HitArea3D") as HitArea3D
		if area:
			area.hitted.connect(_on_bite_hit.bind(pos), CONNECT_ONE_SHOT)

func _on_bite_hit(hurt_area: Area3D, pos: Vector3) -> void:
	if vfx_frames and hit_vfx_anim != &"" and is_instance_valid(hurt_area):
		var p := (hurt_area as Node3D).global_position
		p.y = pos.y
		var s := Vfx.spawn_once(world(), vfx_frames, hit_vfx_anim, pos.lerp(p, 0.5), vfx_pixel_size)
		Vfx.draw_on_top(s)
	if hit_stop > 0.0:
		ScreenFX.hitstop(hit_stop)

## Nhích tới bite_step mét trong ~0,1 s (không lấn vào người mục tiêu).
func _lunge(wolf: Wolf, flat: Vector3) -> bool:
	var dist := bite_step
	if wolf.has_valid_target():
		dist = minf(dist, maxf(wolf.distance_to_target() - 1.0, 0.0))
	if dist <= 0.01:
		return true
	var t := 0.1
	wolf.begin_drive(flat * (dist / t))
	var ok := await _wait(wolf, t)
	if is_instance_valid(wolf):
		wolf.end_drive()
	return ok

## Nhảy lùi ngược hướng cắn, vẫn nhìn về mục tiêu. Gặp vực / tường thì LandEnemy tự chặn.
func _retreat(wolf: Wolf, flat: Vector3) -> void:
	wolf.face_direction(flat)
	wolf.play_anim(retreat_anim)
	wolf.replay_animation()
	wolf.begin_drive(-flat * (retreat_distance / maxf(retreat_time, 0.05)), false)
	await _wait(wolf, retreat_time)
	if is_instance_valid(wolf):
		wolf.end_drive()
		wolf.play_anim(wolf.anim_idle)

## Hướng tới mục tiêu hiện tại (trộn với hướng cũ để người chơi vẫn né được).
func _aim(wolf: Wolf, old: Vector3) -> Vector3:
	if not wolf.has_valid_target():
		return old
	var d := wolf.target.global_position - wolf.global_position
	d.y = 0.0
	if d.length() < 0.01:
		return old
	return old.slerp(d.normalized(), 0.5).normalized()

## Chờ seconds giây vật lý. false: đòn bị cắt (khựng, choáng, chết) → đã dừng di chuyển.
func _wait(wolf: Wolf, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		if not is_instance_valid(wolf):
			return false
		if not wolf.is_attacking() or wolf.is_stunned():
			wolf.end_drive()
			return false
		t += get_physics_process_delta_time()
	return true
