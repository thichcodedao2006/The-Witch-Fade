class_name StagMarker
extends MeshInstance3D

## Vạch báo trên đất của Mộc Hươu (vòng tròn, dải thẳng, hình quạt), màu theo giai đoạn.
## Gọi SAU khi đã thêm vào thế giới. duration > 0: phần tô đậm chạy hết trong duration, nháy trắng
## rồi tự hủy. duration <= 0: đứng yên tới khi bị free (chiêu tự gọi queue_free()).

const SHADER := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_marker.gdshader")
const HEIGHT := 0.04
## Màu theo giai đoạn: GĐ1 xanh lá hệ Cỏ, GĐ2 hồng tha hóa, GĐ3 tím Hắc Tinh.
const PHASE_COLORS := [Color(0.49, 0.84, 0.23), Color(0.76, 0.29, 0.63), Color(0.70, 0.29, 1.0)]

var _mat: ShaderMaterial

func _init() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	mesh = pm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func phase_color(phase: int) -> Color:
	return PHASE_COLORS[clampi(phase, 0, PHASE_COLORS.size() - 1)]

func circle(center: Vector3, radius: float, color: Color, duration: float) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 0)
	global_basis = Basis.IDENTITY
	scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	global_position = center + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(radius * 2.0, radius * 2.0))
	_start(color, duration)
	return self

## Vòng viền nét đứt, không tô (như vòng báo điểm rơi lob() của artifact). width: bề dày nét (m).
func ring(center: Vector3, radius: float, color: Color, duration: float, width := 0.06) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 3)
	_mat.set_shader_parameter(&"rim_m", width)
	global_basis = Basis.IDENTITY
	scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	global_position = center + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(radius * 2.0, radius * 2.0))
	_start(color, duration)
	return self

## Vòng chờ nổ (mine() trong artifact): viền liền nhấp nháy nhanh dần, đĩa mờ (18%) lớn dần từ tâm
## ra hết vòng trong duration giây rồi tự hủy.
func pulse_ring(center: Vector3, radius: float, color: Color, duration: float, width := 0.06) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 4)
	_mat.set_shader_parameter(&"rim_m", width)
	_mat.set_shader_parameter(&"color", color)
	_mat.set_shader_parameter(&"progress", 0.0)
	global_basis = Basis.IDENTITY
	scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	global_position = center + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(radius * 2.0, radius * 2.0))
	var tw := create_tween()
	tw.tween_method(_pulse.bind(maxf(duration, 0.01)), 0.0, duration, duration)
	tw.tween_callback(queue_free)
	return self

func _pulse(t: float, duration: float) -> void:
	var k := t / duration
	_mat.set_shader_parameter(&"progress", k)
	_mat.set_shader_parameter(&"blink", 0.5 + 0.5 * absf(sin(t * (6.0 + k * 14.0))))

## Dải từ from theo dir, dài length, rộng width.
func line(from: Vector3, dir: Vector3, length: float, width: float, color: Color, duration: float) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 1)
	set_line(from, dir, length, width)
	_start(color, duration)
	return self

## Cập nhật dải đang báo (tia bám theo người chơi trong lúc tụ sáng).
func set_line(from: Vector3, dir: Vector3, length: float, width: float) -> void:
	var x := Vector3(dir.x, 0.0, dir.z).normalized()
	if x == Vector3.ZERO:
		return
	global_basis = Basis(x, Vector3.UP, x.cross(Vector3.UP))
	scale = Vector3(length, 1.0, width)
	global_position = from + x * length * 0.5 + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(length, width))

## Hình quạt gốc origin, mở theo dir, dài length, nửa góc half_angle (radian).
func cone(origin: Vector3, dir: Vector3, length: float, half_angle: float, color: Color,
		duration: float) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 2)
	_mat.set_shader_parameter(&"half_angle", half_angle)
	var x := Vector3(dir.x, 0.0, dir.z).normalized()
	global_basis = Basis(x, Vector3.UP, x.cross(Vector3.UP))
	scale = Vector3(length * 2.0, 1.0, length * 2.0)
	global_position = origin + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(length * 2.0, length * 2.0))
	_start(color, duration)
	return self

## Vùng hình quạt kiểu sporeCone() của artifact: viền nét đứt (dash_len m, tỉ lệ nét dash_ratio)
## + phần tô mờ fill_from → fill_to trong duration giây, xong tự hủy. width = 0: chỉ tô, không viền.
func cone_outline(origin: Vector3, dir: Vector3, length: float, half_angle: float, color: Color,
		duration: float, fill_from := 0.1, fill_to := 0.35, width := 0.047, dash_len := 0.234,
		dash_ratio := 0.6) -> StagMarker:
	_mat.set_shader_parameter(&"shape", 5)
	_mat.set_shader_parameter(&"half_angle", half_angle)
	_mat.set_shader_parameter(&"rim_m", width)
	_mat.set_shader_parameter(&"dash_m", dash_len)
	_mat.set_shader_parameter(&"dash_ratio", dash_ratio)
	_mat.set_shader_parameter(&"fill_alpha", fill_from)
	_mat.set_shader_parameter(&"color", color)
	var x := Vector3(dir.x, 0.0, dir.z).normalized()
	global_basis = Basis(x, Vector3.UP, x.cross(Vector3.UP))
	scale = Vector3(length * 2.0, 1.0, length * 2.0)
	global_position = origin + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(length * 2.0, length * 2.0))
	var tw := create_tween()
	tw.tween_method(_set_param.bind(&"fill_alpha"), fill_from, fill_to, maxf(duration, 0.01))
	tw.tween_callback(queue_free)
	return self

func _start(color: Color, duration: float) -> void:
	_mat.set_shader_parameter(&"color", color)
	_mat.set_shader_parameter(&"progress", 0.0)
	if duration <= 0.0:
		return
	var tw := create_tween()
	tw.tween_method(_set_param.bind(&"progress"), 0.0, 1.0, duration)
	tw.tween_method(_set_param.bind(&"flash"), 1.0, 0.0, 0.12)
	tw.tween_method(_set_param.bind(&"alpha"), 1.0, 0.0, 0.12)
	tw.tween_callback(queue_free)

func _set_param(v: float, param: StringName) -> void:
	_mat.set_shader_parameter(param, v)
