# res://scenes/skills/player/moc/skills/root_bind_skill.gd
class_name RootBindSkill
extends AreaSkill

## MOC-02 Rễ Trói. Người chơi khụy gối (anim root_kneel, 13 khung · 16 fps), tay phải đập đất ở khung 4
## → vòng xanh nở dưới chân (cast_ring_scene). Điềm báo (telegraph_scene) hiện ngay tại điểm nhắm,
## hết delay của AreaSkillData thì vùng rễ (zone_scenes) mọc lên.

## Vòng xanh dưới chân người chơi lúc tay chạm đất (tùy chọn).
@export var cast_ring_scene: PackedScene
## Lúc tay chạm đất: khung 4 của root_kneel ở 16 fps = 0,25 s.
@export var cast_ring_delay := 0.25
## Nâng vòng khỏi mặt đất một chút để không chìm vào sàn.
@export var cast_ring_height := 0.03
## Đặt vòng ở chỗ bàn chân HIỆN trên màn hình (sprite billboard lệch khỏi gốc player).
@export var follow_sprite_feet := true
## Hàng pixel của bàn chân trong một ô sheet nhân vật (ô 160, chân ở y = 136).
@export var sprite_feet_row := 136.0

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	_spawn_cast_ring()
	super._execute(level, dir, target)

func _spawn_cast_ring() -> void:
	if cast_ring_scene == null:
		return
	await get_tree().create_timer(cast_ring_delay, false).timeout
	if not is_inside_tree() or not is_instance_valid(caster):
		return
	var feet := caster.global_position + _visual_feet_offset()
	feet = Ground.snap(caster, feet, Ground.WORLD_MASK, 0.5, 3.0)
	spawn_effect(cast_ring_scene, feet + Vector3.UP * cast_ring_height)

## Điểm trên mặt đất mà camera thấy trùng với bàn chân trong sprite người chơi, tính từ gốc player.
## Sprite3D billboard: chân nằm dưới tâm hình theo trục "lên" của camera; chiếu điểm đó dọc
## hướng nhìn của camera xuống mặt đất. Không có Sprite3D / camera thì trả về 0.
func _visual_feet_offset() -> Vector3:
	if not follow_sprite_feet or not is_instance_valid(caster):
		return Vector3.ZERO
	var spr := caster.get_node_or_null(^"Sprite3D") as Sprite3D
	var cam := get_viewport().get_camera_3d()
	if spr == null or cam == null:
		return Vector3.ZERO
	var cell_h := 160.0
	if spr.texture:
		cell_h = spr.texture.get_height() / float(maxi(spr.vframes, 1))
	var below_px := sprite_feet_row - cell_h * 0.5 - spr.offset.y
	var cb := cam.global_transform.basis
	var feet := spr.global_position - cb.y.normalized() * below_px * spr.pixel_size
	var view := -cb.z.normalized()
	var ground_y := caster.global_position.y
	if absf(view.y) < 0.01:
		return Vector3.ZERO
	var hit := feet + view * ((ground_y - feet.y) / view.y)
	var off := hit - caster.global_position
	off.y = 0.0
	return off
