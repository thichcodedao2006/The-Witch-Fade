class_name SkillInstance
extends Node3D

## Một lần thi triển skill. SkillCaster tạo scene, gọi setup() rồi add vào World.
## Lớp con ghi đè _cast() (có thể await) và tự queue_free() khi xong VFX.
## Lớp con khai báo số liệu Lv1 / Lv2 bằng @export và đọc bằng lv(a, b).

const ENEMY_HURT_MASK := 16                  # physics layer 5 "enemy_hurt"

var caster: BaseCharacter
var data: SkillData
var level := 1
## Hướng nhắm trên mặt phẳng XZ (đã chuẩn hóa).
var aim_dir := Vector3.MODEL_FRONT
## Điểm nhắm trên đất (skill đặt vùng). Mặc định = vị trí người dùng.
var target_point := Vector3.ZERO

func setup(p_caster: BaseCharacter, p_data: SkillData, p_level: int,
		p_aim_dir: Vector3, p_target_point: Vector3) -> void:
	caster = p_caster
	data = p_data
	level = p_level
	aim_dir = p_aim_dir
	target_point = p_target_point

func _ready() -> void:
	global_position = target_point
	_cast()

## Ghi đè: logic chính của skill.
func _cast() -> void:
	queue_free()

## Kích thước vùng theo cấp, lấy từ SkillData (cùng nguồn với vùng chỉ báo khi nhắm).
## CIRCLE: x = bán kính. LINE: x = dài, y = rộng.
func area_size() -> Vector2:
	return data.get_area_size(level) if data else Vector2.ZERO

## Chọn giá trị theo cấp.
func lv(lv1: Variant, lv2: Variant) -> Variant:
	return lv2 if level >= 2 else lv1

## Tạo vùng gây đòn của người dùng (auto_hit tắt; gọi hit_once() khi cần).
func make_hit_area(shape: Shape3D, power: float, statuses: Array[StatusData] = [],
		can_react := true) -> HitArea3D:
	var area := HitArea3D.new()
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = ENEMY_HURT_MASK
	area.power = power
	area.element = data.element if data else Constants.Element.NONE
	area.statuses_on_hit = statuses
	area.can_trigger_reaction = can_react
	area.source = caster
	area.skill_id = data.id if data else &""
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	return area

## Chờ đủ frame vật lý để Area3D mới tạo cập nhật danh sách overlap.
func wait_physics(frames := 2) -> void:
	for i in frames:
		await get_tree().physics_frame

func wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false, true).timeout

## Lặp một StatusData n lần để áp n tầng (Bãi Gai Lv2: 2 Gai).
static func repeat_status(status: StatusData, n: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	for i in n:
		out.append(status)
	return out

## Bản sao StatusData với thời gian khác (Trói 1,5 s ở Lv1, 1,8 s ở Lv2).
static func with_duration(status: StatusData, seconds: float) -> StatusData:
	var s: StatusData = status.duplicate()
	s.duration = seconds
	return s

## Rung mọi CameraRig trong scene.
func shake_camera(strength: float, duration: float) -> void:
	get_tree().call_group(&"camera_rig", &"shake", strength, duration)
