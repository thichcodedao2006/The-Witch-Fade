class_name SkillInstance
extends Node

## Nơi THỰC THI một skill: chỉ chứa logic (cách bắn, cách đặt vùng…).
## - Số liệu: SkillData, nạp từ SkillDB theo skill_id.
## - Scene cần sinh ra (đạn, vùng, hiệu ứng): @export ở lớp con, chọn trong Inspector.
## - Mana, hồi chiêu, cấp: SkillCaster kiểm tra và truyền level vào execute().
## Không lưu trạng thái của một lần dùng vào biến thành viên.

@export var skill_id: StringName = &""
## Hiệu ứng tại điểm thi triển lúc vừa bấm (tùy chọn). Hiện trước khi skill chạy.
@export var cast_effect: PackedScene

var data: SkillData
var caster: BaseCharacter
## Skill AIM_RELEASE: số giây người chơi đã giữ phím trước khi thả. SkillCaster gán ngay trước
## execute() (skill INSTANT luôn là 0). Skill tụ lực (vd. Hỏa Quyền) đọc trong _execute().
var charge_time := 0.0

## p_data: truyền thẳng SkillData (đòn của quái, không nằm trong SkillDB).
## Để trống: _ready() nạp từ SkillDB theo skill_id như cũ.
func setup(p_caster: BaseCharacter, p_data: SkillData = null) -> void:
	caster = p_caster
	if p_data:
		data = p_data

func _ready() -> void:
	if data == null:
		data = SkillDB.get_skill(skill_id)
	if data == null:
		push_warning("%s: không tìm thấy skill '%s' trong SkillDB" % [name, skill_id])
	
func get_skill_data() -> SkillData:
	return data

## Lần thi triển vừa rồi có bắt người dùng đứng im không. Lớp con ghi đè (vd. combo đánh thường).
func roots_caster() -> bool:
	return true

## Animation cho lần thi triển vừa rồi (tên gốc, không kèm hướng).
func get_cast_anim() -> StringName:
	return data.cast_anim if data else &""

## Giây cộng thêm vào hồi chiêu của lần thi triển vừa rồi (vd. thời gian gồng).
## SkillCaster đọc ngay sau execute(): hồi chiêu = cooldown của data + giá trị này.
func get_cooldown_delay() -> float:
	return 0.0

## Người chơi nhấn lại phím của skill. true: skill đã xử lý (vd. siết Lốc Lửa),
## SkillCaster bỏ qua lần nhấn này (không nhắm, không báo hồi chiêu).
func on_recast_pressed() -> bool:
	return false

## Skill AIM_RELEASE: SkillCaster gọi lúc bắt đầu giữ phím, mỗi frame khi đang giữ (held = số giây
## đã giữ), và khi thả / hủy (casted = đã thi triển chưa). Lớp con ghi đè để làm hiệu ứng tụ lực.
func charge_begin() -> void:
	pass

func charge_update(_held: float) -> void:
	pass

func charge_end(_casted: bool) -> void:
	pass

## Skill AIM_RELEASE: true = tự thi triển ngay dù người chơi chưa thả phím (vd. tụ lực đã đầy).
## SkillCaster hỏi mỗi frame khi đang giữ, sau charge_update().
func should_auto_release(_held: float) -> bool:
	return false

func execute(level: int, dir: Vector3, target: Vector3) -> void:
	if data == null or caster == null:
		return
	spawn_effect(cast_effect, get_cast_origin(dir))
	_execute(level, dir, target)

## Lớp con ghi đè: cách thi triển.
func _execute(_level: int, _dir: Vector3, _target: Vector3) -> void:
	pass

# =================== Helper ===================

func get_cast_origin(dir: Vector3, point_name: StringName = &"") -> Vector3:
	return caster.get_cast_origin(point_name if point_name != &"" else data.cast_point, dir)

func world() -> Node:
	return caster.get_parent() if caster.get_parent() else get_tree().current_scene

func add_to_world(node: Node3D, pos: Vector3) -> void:
	node.position = pos              # World nằm ở gốc toạ độ nên position = global_position
	world().add_child(node)
	node.global_position = pos       # đảm bảo đúng cả khi World không ở gốc
	
func spawn_effect(scene: PackedScene, pos: Vector3) -> Node3D:
	if scene == null:
		return null
	var fx: Node3D = scene.instantiate()
	add_to_world(fx, pos)
	return fx

## Sinh một SkillEntity: cấu hình TRƯỚC khi thêm vào thế giới.
## before_add (tùy chọn): hàm nhận thực thể, chạy sau configure() và trước add_child(),
## dùng để gán thêm thuộc tính mà _ready() của thực thể cần.
func spawn_entity(scene: PackedScene, pos: Vector3, level: int, dir: Vector3,
		before_add := Callable()) -> SkillEntity:
	if scene == null:
		push_warning("%s: thiếu scene thực thể" % skill_id)
		return null
	var e := scene.instantiate() as SkillEntity
	if e == null:
		push_warning("%s: gốc scene thực thể không phải SkillEntity" % skill_id)
		return null
	e.configure(caster, data, level, dir, pos)
	if before_add.is_valid():
		before_add.call(e)
	world().add_child(e)
	return e
