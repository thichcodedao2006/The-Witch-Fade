class_name VineLashSkill
extends EnemyMeleeSkill

## VINE-01 · Quất dây của Dây leo ký sinh: một roi quất thẳng từ thân dây về phía mục tiêu.
## Theo kịch bản (assets/monsters/moc/README.md §7): đòn cast ở 0,35·d của anim whip (EnemyAttack.windup),
## vệt roi "whip" bay ra từ thân (lệch về phía mục tiêu whip_origin_ahead m, cao whip_origin_height m),
## hit_delay giây sau (~0,6·d) thì gây đòn trên cả đường roi, trúng thì "hit" tại mục tiêu + dừng hình.
## Vùng đánh: hit_scene (MeleeHit, BoxShape3D) dài × rộng = SkillData.area_size (LINE: x = dài, y = rộng),
## đặt từ gốc quái chạy theo hướng đánh. vfx_frames = VINE-01, vfx_anim = "whip".

@export_group("Roi")
@export var whip_origin_ahead := 0.6
@export var whip_origin_height := 0.9
## Điểm neo của vệt roi trong khung (gốc roi) → offset để gốc roi trùng vị trí đặt.
@export var whip_offset_px := Vector2(40, 6)
## Từ lúc ra đòn tới lúc roi chạm (giây).
@export var hit_delay := 0.14
## Hiệu ứng khi trúng (cùng vfx_frames).
@export var hit_vfx_anim: StringName = &"hit"
@export var hit_vfx_height := 1.1
## Dừng hình (giây thật) khi quất trúng. 0 = tắt.
@export var hit_stop := 0.04

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = caster.forward()
	if vfx_frames and vfx_anim != &"":
		var origin := caster.global_position + flat * whip_origin_ahead + Vector3.UP * whip_origin_height
		var s := Vfx.spawn_once(world(), vfx_frames, vfx_anim, origin, vfx_pixel_size, whip_offset_px, false)
		Vfx.orient_to_screen(s, flat)
		Vfx.draw_on_top(s)
	await get_tree().create_timer(hit_delay, false).timeout
	if not _still_attacking():
		return
	var pos := caster.global_position + Vector3.UP * hit_height
	var e := spawn_entity(hit_scene, pos, level, flat)
	if e:
		var area := e.get_node_or_null("HitArea3D") as HitArea3D
		if area:
			area.hitted.connect(_on_whip_hit, CONNECT_ONE_SHOT)

func _on_whip_hit(hurt_area: Area3D) -> void:
	if vfx_frames and hit_vfx_anim != &"" and is_instance_valid(hurt_area):
		var who := hurt_area.owner as Node3D
		var p := who.global_position if who else (hurt_area as Node3D).global_position
		var s := Vfx.spawn_once(world(), vfx_frames, hit_vfx_anim, p + Vector3.UP * hit_vfx_height, vfx_pixel_size)
		Vfx.draw_on_top(s)
	if hit_stop > 0.0:
		ScreenFX.hitstop(hit_stop)

## Quái còn đang ra đòn (không bị choáng, chưa chết).
func _still_attacking() -> bool:
	if not is_instance_valid(caster):
		return false
	if caster.has_method(&"is_attacking"):
		return caster.call(&"is_attacking")
	return true
