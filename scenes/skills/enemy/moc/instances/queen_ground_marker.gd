class_name QueenGroundMarker
extends MeshInstance3D

## Vạch báo trên đất của Ong chúa, dùng sprite artifact v2.3 (QueenFx):
## - circle(): fx_telegraph_circle_<màu> (viền + fill lớn dần + nháy trắng 20% cuối);
##   vòng trắng = 40 vạch gió fx_gale_dash xoay; vòng xanh = fx_punish_ring rút dần.
## - net_ring(): 24 đoạn fx_net_ring_dash xoay quanh elip (Mưa gai thu lưới).
## - line(): dải lát tile (fx_telegraph_line_tile / fx_fan_warn_* / fx_formation_tile) qua shader.
## Gọi SAU khi đã thêm vào thế giới. duration > 0: tự hủy khi hết; <= 0: đứng yên tới khi bị free.

const HEIGHT := 0.05
const TILE_LINE := preload("res://assets/monsters/moc/queen_bee/vfx/v23/fx_telegraph_line_tile.png")
const TILE_FORMATION := preload("res://assets/monsters/moc/queen_bee/vfx/v23/fx_formation_tile.png")
const TILE_FAN := {
	&"honey": preload("res://assets/monsters/moc/queen_bee/vfx/v23/fx_fan_warn_honey.png"),
	&"poison": preload("res://assets/monsters/moc/queen_bee/vfx/v23/fx_fan_warn_poison.png"),
	&"red": preload("res://assets/monsters/moc/queen_bee/vfx/v23/fx_fan_warn_red.png"),
}
## Dải mảnh hơn mức này (m) là vạch báo hướng bắn (fan warn).
const FAN_WIDTH := 0.5

var _mat: ShaderMaterial
var _spin := 0.0
var _ring: Node3D

func _ready() -> void:
	_mat = (material_override as ShaderMaterial).duplicate()
	material_override = _mat

func _process(delta: float) -> void:
	if _ring and _spin != 0.0:
		_ring.rotate_y(_spin * delta)

## Vòng tròn tâm center. arc_drain: vòng phản công (xanh) rút dần thay cho fill.
func circle(center: Vector3, radius: float, color: Color, duration: float,
		fill := true, arc_drain := false) -> void:
	mesh = null
	global_position = center + Vector3.UP * HEIGHT
	var kind := QueenFx.color_kind(color)
	if arc_drain or kind == &"green":
		_punish(radius, duration)
	elif kind == &"white":
		_dash_ring(&"fx_gale_dash", 40, radius, 2.0, duration, 0.4)
	else:
		_telegraph(kind, radius, duration, fill)

## Vòng lưới đứt đoạn bán kính radius, xoay −0,6 vòng/s (Thu lưới).
func net_ring(center: Vector3, radius: float, duration: float) -> void:
	mesh = null
	global_position = center + Vector3.UP * HEIGHT
	_dash_ring(&"fx_net_ring_dash", 24, radius, -0.6 * TAU, duration, 0.15)

## Dải từ from dọc theo dir, dài length, rộng width.
func line(from: Vector3, dir: Vector3, length: float, width: float, color: Color, duration: float) -> void:
	var x := Vector3(dir.x, 0.0, dir.z).normalized()
	global_basis = Basis(x, Vector3.UP, x.cross(Vector3.UP))
	scale = Vector3(length, 1.0, width)
	global_position = from + x * length * 0.5 + Vector3.UP * HEIGHT
	_mat.set_shader_parameter(&"size", Vector2(length, width))
	var kind := QueenFx.color_kind(color)
	var fan := width < FAN_WIDTH
	if fan:
		# 18×4 px: tile dài = 4,5 × bề rộng; tia mọc ra trong nửa đầu thời gian.
		_mat.set_shader_parameter(&"tile_tex", TILE_FAN.get(kind, TILE_FAN[&"red"]))
		_mat.set_shader_parameter(&"frames", 2)
		_mat.set_shader_parameter(&"tip_frame", true)
		_mat.set_shader_parameter(&"tile_m", Vector2(width * 4.5, 0.0))
		_mat.set_shader_parameter(&"base_alpha", 1.0)
	elif kind == &"honey":
		_mat.set_shader_parameter(&"tile_tex", TILE_FORMATION)
		_mat.set_shader_parameter(&"frames", 2)
		_mat.set_shader_parameter(&"fps", 11.0)
		_mat.set_shader_parameter(&"tile_m", Vector2(16.0, 16.0) * QueenFx.PX)
	else:
		_mat.set_shader_parameter(&"tile_tex", TILE_LINE)
		_mat.set_shader_parameter(&"frames", 4)
		_mat.set_shader_parameter(&"fps", 16.0)
		_mat.set_shader_parameter(&"tile_m", Vector2(width * 2.0, 0.0))
	if duration <= 0.0:
		return
	var tw := create_tween()
	if fan:
		_mat.set_shader_parameter(&"reveal", 0.0)
		tw.tween_method(_set_param.bind(&"reveal"), 0.0, 1.0, duration * 0.5)
		tw.tween_interval(duration * 0.3)
	else:
		tw.tween_method(_set_param.bind(&"progress"), 0.0, 1.0, duration * 0.8)
	tw.tween_callback(_flash_line)
	tw.tween_interval(duration * 0.2)
	tw.tween_callback(queue_free)

# =================== Nội bộ ===================

func _telegraph(kind: StringName, radius: float, duration: float, fill: bool) -> void:
	var anim := StringName("fx_telegraph_circle_" + str(kind))
	var rim := _flat_frame(anim, 0, radius)
	if not fill:
		rim.modulate.a = 0.7
		if duration > 0.0:
			QueenFx.fade_out(rim, duration, 0.25)
			create_tween().tween_callback(queue_free).set_delay(duration)
		return
	var fill_s := _flat_frame(anim, 1, radius)
	# Fill đậm để thấy vòng "đầy dần" (căn thời điểm né).
	fill_s.modulate.a = 0.8
	if duration <= 0.0:
		return
	var base := fill_s.scale
	fill_s.scale = base * 0.01
	var tw := create_tween()
	tw.tween_property(fill_s, "scale", base, duration)
	tw.parallel().tween_callback(_flash_rim.bind(rim, anim)).set_delay(duration * 0.8)
	tw.tween_callback(queue_free)

func _flat_frame(anim: StringName, frame: int, radius: float) -> AnimatedSprite3D:
	var s := QueenFx.make(anim, true)
	add_child(s)
	QueenFx.lay_flat(s, global_position - Vector3.UP * HEIGHT, radius, &"fx_telegraph_circle")
	s.frame = frame
	return s

func _flash_rim(rim: AnimatedSprite3D, anim: StringName) -> void:
	if not is_instance_valid(rim):
		return
	var tw := create_tween().set_loops(6)
	tw.tween_callback(func() -> void: rim.frame = 2)
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void: rim.frame = 0)
	tw.tween_interval(0.05)

func _flash_line() -> void:
	var tw := create_tween().set_loops(4)
	tw.tween_callback(_set_param.bind(1.0, &"flash"))
	tw.tween_interval(0.05)
	tw.tween_callback(_set_param.bind(0.0, &"flash"))
	tw.tween_interval(0.05)

func _punish(radius: float, duration: float) -> void:
	var s := QueenFx.make(&"fx_punish_ring", true)
	add_child(s)
	QueenFx.lay_flat(s, global_position - Vector3.UP * HEIGHT, radius, &"fx_punish_ring")
	_ring = s
	_spin = 0.8
	if duration <= 0.0:
		return
	# Nhịp alpha + thu nhỏ dần theo thời gian còn lại của cửa sổ phản công.
	var base := s.scale
	var tw := create_tween()
	tw.tween_property(s, "scale", base * 0.35, duration)
	tw.parallel().tween_method(func(t: float) -> void:
		if is_instance_valid(s):
			s.modulate.a = 0.65 + 0.35 * sin(t * TAU * 3.0), 0.0, duration, duration)
	tw.tween_callback(queue_free)

func _dash_ring(anim: StringName, count: int, radius: float, spin: float, duration: float, fade: float) -> void:
	_ring = Node3D.new()
	add_child(_ring)
	_spin = spin
	for i in count:
		var a := TAU * i / count
		var s := QueenFx.make(anim, true)
		_ring.add_child(s)
		var p := Vector3(cos(a), 0.0, sin(a)) * radius
		# Đoạn vạch tiếp tuyến với vòng.
		s.basis = Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(1.5, 3.0, 1.5))
		s.position = p
		s.play(anim)
	if duration > 0.0:
		modulate_ring(0.0)
		var tw := create_tween()
		tw.tween_method(modulate_ring, 0.0, 1.0, fade)
		tw.tween_interval(maxf(duration - fade * 2.0, 0.0))
		tw.tween_method(modulate_ring, 1.0, 0.0, fade)
		tw.tween_callback(queue_free)

func modulate_ring(a: float) -> void:
	if _ring == null:
		return
	for c in _ring.get_children():
		(c as AnimatedSprite3D).modulate.a = a

func _set_param(v: float, param: StringName) -> void:
	_mat.set_shader_parameter(param, v)
