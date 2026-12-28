# res://skills/core/skill_data.gd
class_name SkillData
extends Resource

## Thông tin CHUNG của mọi skill. Loại skill nào cần thêm thì extends, không thêm trường vào đây.

enum AreaShape { NONE, CIRCLE, LINE, CONE }
enum CastMode { AIM_RELEASE, INSTANT }

@export var id: StringName = &""
@export var display_name := ""
@export var element: Constants.Element = Constants.Element.NONE
@export var category: Constants.SkillCategory = Constants.SkillCategory.ATTACK
@export_multiline var description := ""
@export var icon: Texture2D

@export_group("Cấp")
@export_range(1, 2) var min_level := 1
@export_range(1, 2) var max_level := 2

@export_group("Số liệu theo cấp [Lv1, Lv2]")
@export var power: Array[float] = [0.0, 0.0]
@export var mana_cost: Array[float] = [0.0, 0.0]
@export var cooldown: Array[float] = [0.0, 0.0]
@export var knockback: Array[float] = [0.0, 0.0]
## Lực hất lên (m/s) theo cấp. > 0: mục tiêu bị hất bay lên rồi rơi xuống.
@export var knockup: Array[float] = [0.0, 0.0]

@export_group("Nhắm")
## Vùng chỉ báo khi giữ phím nhắm. CIRCLE: x = bán kính. LINE: x = dài, y = rộng.
@export var area_shape: AreaShape = AreaShape.NONE
@export var area_size: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## Skill đặt vùng: tâm vùng tại con trỏ, kẹp trong tầm này. 0 = tại người dùng.
@export var target_range := 0.0

@export_group("Thi triển")
@export var cast_mode: CastMode = CastMode.AIM_RELEASE
@export var cast_lock := 0.0
@export var cast_point: StringName = &"CastPoint"
## Animation lúc thi triển (tên gốc, không kèm hướng). Để trống: vừa đi vừa bắn như cũ.
@export var cast_anim: StringName = &"attack_staff"
## Scene SkillInstance của skill này (dùng khi gắn skill theo id, vd. từ cây kỹ năng).
## Scene đó chỉ lưu skill_id (chuỗi) nên không bị vòng tham chiếu.
@export var scene: PackedScene
## Cảnh xem trước trong bảng Kỹ năng (gốc: SkillPreview). Để trống: không hiện nút Xem trước.
@export var preview_scene: PackedScene


func clamp_level(level: int) -> int:
	return clampi(level, min_level, max_level)

func get_power(level: int) -> float:
	return _f(power, level)

func get_mana_cost(level: int) -> float:
	return _f(mana_cost, level)

func get_cooldown(level: int) -> float:
	return _f(cooldown, level)

func get_knockback(level: int) -> float:
	return _f(knockback, level)

func get_knockup(level: int) -> float:
	return _f(knockup, level)

## > 0: vùng chỉ báo LINE vẽ thêm đường chấm tới tầm này (m), vd. tầm nắm đấm bay.
func get_dotted_range() -> float:
	return 0.0

func get_area_size(level: int) -> Vector2:
	var v: Variant = pick(area_size, level)
	return v if v != null else Vector2.ZERO

func is_ultimate() -> bool:
	return category == Constants.SkillCategory.ULTIMATE

func is_basic() -> bool:
	return category == Constants.SkillCategory.BASIC

## Phần tử theo cấp. Mảng ngắn hơn cấp thì lấy phần tử cuối. Mảng rỗng trả về null.
static func pick(values: Array, level: int) -> Variant:
	if values.is_empty():
		return null
	return values[clampi(level - 1, 0, values.size() - 1)]

func _f(values: Array, level: int) -> float:
	var v: Variant = pick(values, level)
	return 0.0 if v == null else float(v)

func _i(values: Array, level: int, default := 0) -> int:
	var v: Variant = pick(values, level)
	return default if v == null else int(v)

## Áp thời gian khống chế theo cấp lên danh sách hiệu ứng.
## Hiệu ứng is_control được nhân bản với duration mới; hiệu ứng khác giữ nguyên.
## duration <= 0: giữ thời gian gốc của StatusData.
static func with_control_duration(statuses: Array[StatusData], duration: float) -> Array[StatusData]:
	var out: Array[StatusData] = []
	for s in statuses:
		if s == null:
			continue
		if s.is_control and duration > 0.0:
			var c: StatusData = s.duplicate()
			c.duration = duration
			out.append(c)
		else:
			out.append(s)
	return out
