# res://skills/core/skill_entity.gd
class_name SkillEntity
extends Node3D

## Script gốc cho node gốc của scene vùng / bẫy do skill sinh ra (vùng rễ, bãi gai…).
## SkillInstance gọi configure() TRƯỚC khi thêm vào thế giới, nên _ready() đã có đủ dữ liệu.

@export var scale_with_level := false

var caster: BaseCharacter
var data: SkillData
var level := 1
var aim_dir := Vector3.MODEL_FRONT
var spawn_position := Vector3.ZERO
var _base_scale := Vector3.ZERO      # scale của node gốc lúc dựng, lưu ở lần vào cây đầu tiên\

func configure(p_caster: BaseCharacter, p_data: SkillData, p_level: int,
		p_dir: Vector3, p_pos: Vector3) -> SkillEntity:
	caster = p_caster
	data = p_data
	level = p_level
	aim_dir = Vector3(p_dir.x, 0.0, p_dir.z).normalized()
	spawn_position = p_pos
	return self

func _enter_tree() -> void:
	global_position = spawn_position
	if _base_scale == Vector3.ZERO:
		_base_scale = scale
	if scale_with_level and data:
		var base := data.get_area_size(data.min_level).x
		var r := data.get_area_size(level).x
		if base > 0.0 and r > 0.0:
			scale = _base_scale * r

func area_size() -> Vector2:
	return data.get_area_size(level) if data else Vector2.ZERO

# =================== Vùng gây đòn ===================

## Gán dữ liệu lúc chạy cho một HitArea3D có sẵn trong scene.
func setup_hit_area(area: HitArea3D, power: float, statuses: Array[StatusData] = [],
		can_react := true) -> HitArea3D:
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = caster.target_hurt_mask
	area.power = power
	area.element = data.element
	area.statuses_on_hit = statuses
	area.can_trigger_reaction = can_react and not data.is_basic()
	area.knockback_force = data.get_knockback(level)
	area.knockup_force = data.get_knockup(level)
	area.source = caster
	area.skill_id = data.id
	return area

## Chỉnh kích thước vùng theo area_size của cấp hiện tại (khớp vòng chỉ báo).
## CIRCLE: bán kính = x. LINE: dài = x (trục Z), rộng = y (trục X).
func fit_hit_area(area: HitArea3D) -> void:
	var cs := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs == null or cs.shape == null:
		return
	cs.shape = cs.shape.duplicate()
	var size := area_size()
	if size == Vector2.ZERO:
		return
	if cs.shape is CylinderShape3D:
		(cs.shape as CylinderShape3D).radius = size.x
	elif cs.shape is SphereShape3D:
		(cs.shape as SphereShape3D).radius = size.x
	elif cs.shape is BoxShape3D:
		var box := cs.shape as BoxShape3D
		box.size = Vector3(size.y, box.size.y, size.x)
		cs.position.z = size.x * 0.5

## Xoay node cho trục +Z hướng theo aim_dir.
func face_aim(node: Node3D) -> void:
	if aim_dir.length() > 0.01:
		node.global_basis = Basis.looking_at(-aim_dir, Vector3.UP)

# =================== Chờ ===================

func wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false, true).timeout

func wait_physics(frames := 2) -> void:
	for i in frames:
		await get_tree().physics_frame

## Gọi sau mỗi await. false: đã bị gỡ hoặc người dùng không còn, tự queue_free().
func still_valid() -> bool:
	if is_inside_tree() and is_instance_valid(caster):
		return true
	if not is_queued_for_deletion():
		queue_free()
	return false

# =================== Hình ảnh ===================

func shake_camera(strength: float, duration: float) -> void:
	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", strength, duration)

## Chiều dài ảnh (trục X) nằm dọc theo dir trên mặt đất, mặt ảnh quay về camera.
func orient_along_ground(sprite: SpriteBase3D, dir: Vector3, toward_camera := 0.5) -> void:
	var x := Vector3(dir.x, 0.0, dir.z).normalized()
	var cam := get_viewport().get_camera_3d()
	var to_cam := Vector3.UP
	if cam:
		to_cam = (cam.global_position - sprite.global_position).normalized()
	var z := (to_cam - x * to_cam.dot(x)).normalized()
	var y := z.cross(x)
	var keep_scale := sprite.scale
	sprite.global_basis = Basis(x, y, z)
	sprite.scale = keep_scale
	sprite.flip_v = y.y < 0.0
	sprite.global_position += to_cam * toward_camera

## Sprite nằm phẳng trên mặt đất. Ảnh vẽ nhìn từ trên xuống.
func lay_flat(sprite: SpriteBase3D, height := 0.02) -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.axis = Vector3.AXIS_Y
	sprite.offset = Vector2.ZERO
	sprite.position.y = height

# =================== Animation ===================
## Độ dài (giây) của một animation trên sprite. Không có animation thì trả về 0.
static func anim_length(sprite: AnimatedSprite3D, anim: StringName) -> float:
	var sf := sprite.sprite_frames
	if sf == null or not sf.has_animation(anim):
		return 0.0
	var fps := sf.get_animation_speed(anim)
	if fps <= 0.0:
		return 0.0
	var units := 0.0
	for i in sf.get_frame_count(anim):
		units += sf.get_frame_duration(anim, i)
	return units / fps
