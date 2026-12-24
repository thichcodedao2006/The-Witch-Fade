# res://scenes/skills/player/moc/skills/root_bind_skill.gd
class_name RootBindSkill
extends AreaSkill

## MOC-02 Rễ Trói. Người chơi dang hai tay rồi vỗ vào nhau, vừa đi vừa dùng được (như lúc siết Lốc Lửa).
## Vùng rễ (zone_scenes: root_rise.tscn) sinh ngay lúc bấm và tự chạy theo nhịp vỗ tay.

## Bàn tay trong ô sprite 160 × 160 ở khung chạm nhau (khung 3) của root_clap / root_clap_walk.
const CLAP_HAND := {
	"down": Vector2(81, 96), "down_right": Vector2(100, 91), "right": Vector2(106, 80),
	"up_right": Vector2(97, 70), "up": Vector2(79, 66), "up_left": Vector2(60, 72),
	"left": Vector2(54, 82), "down_left": Vector2(63, 93),
}

## Animation khi đang đi. Đứng yên thì dùng cast_anim của SkillData.
@export var walk_anim: StringName = &"root_clap_walk"
## Nhanh hơn mức này (m/s) thì tính là đang đi.
@export var walk_speed_min := 0.5
## Hai tay chạm nhau: khung 3 của root_clap ở 16 fps.
@export var clap_time := 0.1875
## Lá bung ra ở chỗ hai tay chạm nhau.
@export var clap_effect: PackedScene
@export var clap_effect_scale := 0.75


func roots_caster() -> bool:
	return false


func get_cast_anim() -> StringName:
	if is_instance_valid(caster) and Vector2(caster.velocity.x, caster.velocity.z).length() > walk_speed_min:
		return walk_anim
	return super.get_cast_anim()


func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var feet := _visual_feet_offset()
	spawn_entity(SkillData.pick(zone_scenes, level), target, level, dir, func(e: SkillEntity) -> void:
		var zone := e as RootRise
		zone.clap_time = clap_time
		zone.feet_offset = feet)
	_spawn_clap()


func _spawn_clap() -> void:
	if clap_effect == null:
		return
	await get_tree().create_timer(clap_time, false).timeout
	if not is_inside_tree() or not is_instance_valid(caster):
		return
	var fx := spawn_effect(clap_effect, _hand_point())
	fx.scale = Vector3.ONE * clap_effect_scale


## Đổi pixel bàn tay trong ô sprite thành điểm trong thế giới (sprite luôn quay về camera).
func _hand_point() -> Vector3:
	var spr := caster.sprite
	var cam := get_viewport().get_camera_3d()
	if spr == null or cam == null:
		return caster.global_position + Vector3.UP
	var px: Vector2 = CLAP_HAND.get(caster.direction, CLAP_HAND["down"])
	var half := SPRITE_CELL * 0.5
	var cb := cam.global_basis.orthonormalized()
	return spr.global_position + cb.x * (px.x - half + spr.offset.x) * spr.pixel_size \
		+ cb.y * (half - px.y + spr.offset.y) * spr.pixel_size
