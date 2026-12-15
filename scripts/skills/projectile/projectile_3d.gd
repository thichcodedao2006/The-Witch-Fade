# res://combat/projectile_3d.gd
class_name Projectile3D
extends HitArea3D

## Mọi viên đạn vào nhóm này (vùng chặn đạn như sương MOC-07 tìm theo nhóm).
const GROUP := &"projectile"

## Script gốc của scene đạn. Bay thẳng trên mặt phẳng XZ, trúng HurtArea đầu tiên
## thì hiện hiệu ứng trúng và tự hủy. ProjectileSkill gán dữ liệu lúc chạy trước add_child().

@export_group("Hình ảnh")
@export var visual: Node3D
## Lật hình theo chiều dọc khi bay sang trái, để hình không bị lộn ngược.
@export var keep_upright := true
## Đẩy hình về phía camera (mét) để đuôi vệt không cắm xuống đất khi bay ra xa camera.
@export var toward_camera := 0.6

@export_group("Bay")
@export var speed := 18.0
## Tầm bay mặc định. Skill ghi đè bằng range_m trong ProjectileSkillData.
@export var max_distance := 7.0

@export_group("Va chạm tường")
@export var destroy_on_wall := true
## Xuyên mục tiêu: trúng vẫn bay tiếp tới hết tầm / tường.
@export var pierce := false
@export_flags_3d_physics var wall_mask := 1

@export_group("Hiệu ứng")
@export var hit_effect: PackedScene
@export var hit_effect_height := 0.8

@export_group("Hiệu ứng đặc biệt")
## Chỉ có khi skill chọn viên này (vd. Gai, theo bonus_chance của skill).
## Hiệu ứng luôn gây ra khi trúng thì khai báo ở ô statuses_on_hit.
@export var bonus_status: StatusData

## Hướng bay, skill gán lúc chạy.
var direction := Vector3.ZERO

var _velocity := Vector3.ZERO
var _travelled := 0.0
var _done := false

var _visual_scale := Vector3.ONE

func _ready() -> void:
	auto_hit_on_enter = true
	collision_layer = 0
	super._ready()
	add_to_group(GROUP)
	CutsceneDirector.join_world_hold(self)
	hitted.connect(_on_hitted)
	_velocity = direction.normalized() * speed
	if visual:
		_visual_scale = visual.scale
		_orient_visual()


## Skill gọi để viên này mang thêm hiệu ứng đặc biệt.
func enable_bonus_status() -> void:
	if bonus_status == null:
		return
	statuses_on_hit = statuses_on_hit.duplicate()
	statuses_on_hit.append(bonus_status)

func _physics_process(delta: float) -> void:
	if _done:
		return
	var step := _velocity * delta
	if destroy_on_wall and _hit_wall(step):
		return
	global_position += step
	_travelled += step.length()
	_orient_visual()
	if _travelled >= max_distance:
		_on_reach_max_distance()

## Bay hết tầm. Lớp con ghi đè (vd. cầu lửa heavy nổ ở cuối đường).
func _on_reach_max_distance() -> void:
	_done = true
	queue_free()

## Bị chặn giữa đường (vd. sương MOC-07): biến mất tại chỗ, có hit_effect như khi trúng.
func block() -> void:
	if _done:
		return
	_finish(global_position)

func hit(hurt_area: Area3D) -> bool:
	if _done:
		return false
	var hurt := hurt_area as HurtArea3D
	if hurt and (hurt.health == null or hurt.health.is_dead):
		return false
	return super.hit(hurt_area)

func _on_hitted(area: Area3D) -> void:
	if pierce:
		return
	_finish(area.global_position + Vector3.UP * hit_effect_height)

## Bắn tia ngang theo quãng sắp bay thay vì dùng body_entered:
## - Jolt mặc định không cho Area3D thấy StaticBody3D, nên body_entered không bao giờ phát.
## - Tường và mặt đất cùng layer "world"; tia nằm ngang nên mặt đất không chặn đạn.
## - Đạn nhanh không xuyên qua tường mỏng.
func _hit_wall(step: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step, wall_mask)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return false
	_finish(result.position)
	return true

func _finish(effect_pos: Vector3) -> void:
	_done = true
	if hit_effect:
		var fx: Node3D = hit_effect.instantiate()
		Vfx.draw_on_top(fx)
		get_parent().add_child(fx)
		fx.global_position = effect_pos
	queue_free()
	
func _face_direction() -> void:
	Orient.face_ground(self, _velocity)

## Visual phẳng với màn hình (như Billboard), xoay trong mặt phẳng màn hình theo hướng bay.
func _orient_visual() -> void:
	if visual:
		Orient.face_screen(visual, global_position, _velocity, toward_camera, keep_upright, _visual_scale)
