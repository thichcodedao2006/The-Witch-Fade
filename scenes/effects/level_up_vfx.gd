extends Node3D
class_name LevelUpVfx

## Hiệu ứng 3D lên cấp dịu mắt (kiểu hào quang vàng ấm + sao lấp lánh 4 cánh + vòng sáng mềm dưới chân),
## đặt luồng sáng & quầng sáng ở phía sau/dưới để nhân vật luôn hiển thị rõ nét, không bị chói trắng.

const BEAM_SHADER := preload("res://scenes/effects/shaders/level_up_beam.gdshader")
const RING_SHADER := preload("res://scenes/effects/shaders/level_up_ring.gdshader")
const BURST_SHADER := preload("res://scenes/effects/shaders/level_up_burst.gdshader")

var _beam_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _burst_mat: ShaderMaterial
var _beam_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _burst_mesh: MeshInstance3D
var _light: OmniLight3D

func _ready() -> void:
	_build_visuals()
	_play()

func _build_visuals() -> void:
	# 1. Luồng sáng vàng dịu chiếu từ trên xuống (đặt lùi nhẹ phía sau nhân vật để không che mặt)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.78
	cyl.bottom_radius = 1.05
	cyl.height = 7.5
	cyl.radial_segments = 24
	cyl.rings = 4
	cyl.cap_top = false
	cyl.cap_bottom = false

	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	_beam_mat.render_priority = -2
	_beam_mat.set_shader_parameter("drop_progress", 0.0)
	_beam_mat.set_shader_parameter("alpha", 0.0)

	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "LightBeam"
	_beam_mesh.mesh = cyl
	_beam_mesh.material_override = _beam_mat
	_beam_mesh.position = Vector3(0.0, 3.75, -0.25)
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_mesh)

	# 2. Quầng sáng vàng ấm + vòng năng lượng mờ mềm lan rộng dưới chân
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(5.4, 5.4)

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = RING_SHADER
	_ring_mat.render_priority = -2
	_ring_mat.set_shader_parameter("progress", 0.0)
	_ring_mat.set_shader_parameter("alpha", 0.0)

	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "GroundRing"
	_ring_mesh.mesh = ring_plane
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.position = Vector3(0.0, 0.05, 0.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mesh)

	# 3. Hào quang bùng nổ mềm phía sau nhân vật + đèn OmniLight3D vàng ấm dịu
	var burst_quad := QuadMesh.new()
	burst_quad.size = Vector2(3.2, 3.2)

	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = BURST_SHADER
	_burst_mat.render_priority = -1
	_burst_mat.set_shader_parameter("alpha", 0.0)

	_burst_mesh = MeshInstance3D.new()
	_burst_mesh.name = "BurstFlash"
	_burst_mesh.mesh = burst_quad
	_burst_mesh.material_override = _burst_mat
	_burst_mesh.position = Vector3(0.0, 0.95, -0.22)
	_burst_mesh.scale = Vector3.ONE * 0.45
	_burst_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_burst_mesh)

	_light = OmniLight3D.new()
	_light.name = "PulseLight"
	_light.position = Vector3(0.0, 1.15, 0.0)
	_light.light_color = Color("#FFCA54")
	_light.light_energy = 0.0
	_light.omni_range = 6.5
	add_child(_light)

	# 4. Hạt sao 4 cánh lấp lánh (✦) tỏa quanh nhân vật + hạt sáng nhỏ bay lên
	var star_mat := MaterialBank.shared(&"level_up_star", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _make_star_tex()
		return m)

	var star_quad := QuadMesh.new()
	star_quad.size = Vector2(0.32, 0.32)
	star_quad.material = star_mat

	# Các ngôi sao 4 cánh lấp lánh bay tỏa nhẹ quanh nhân vật
	var stars := CPUParticles3D.new()
	stars.name = "StarSparkles"
	stars.position = Vector3(0.0, 0.85, 0.0)
	stars.mesh = star_quad
	stars.one_shot = true
	stars.explosiveness = 0.72
	stars.amount = 26
	stars.lifetime = 1.15
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	stars.emission_ring_axis = Vector3.UP
	stars.emission_ring_height = 1.1
	stars.emission_ring_radius = 1.15
	stars.emission_ring_inner_radius = 0.45
	stars.direction = Vector3(0.0, 0.55, 0.0)
	stars.spread = 155.0
	stars.initial_velocity_min = 0.9
	stars.initial_velocity_max = 2.1
	stars.gravity = Vector3(0.0, 0.15, 0.0)
	stars.damping_min = 1.6
	stars.damping_max = 2.4
	stars.scale_amount_min = 0.55
	stars.scale_amount_max = 1.25
	stars.scale_amount_curve = _twinkle_curve()
	stars.color_ramp = _star_gradient()
	add_child(stars)
	stars.emitting = true

	# Các đốm sáng vàng ấm nhỏ trôi nhẹ lên trên
	var orb_mat := MaterialBank.shared(&"level_up_orb", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _make_glow_orb_tex()
		return m)

	var orb_quad := QuadMesh.new()
	orb_quad.size = Vector2(0.16, 0.16)
	orb_quad.material = orb_mat

	var motes := CPUParticles3D.new()
	motes.name = "RisingMotes"
	motes.position = Vector3(0.0, 0.25, 0.0)
	motes.mesh = orb_quad
	motes.one_shot = true
	motes.explosiveness = 0.25
	motes.amount = 22
	motes.lifetime = 1.4
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_height = 0.5
	motes.emission_ring_radius = 1.05
	motes.emission_ring_inner_radius = 0.35
	motes.direction = Vector3.UP
	motes.spread = 22.0
	motes.initial_velocity_min = 1.1
	motes.initial_velocity_max = 2.2
	motes.gravity = Vector3(0.0, 0.25, 0.0)
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.05
	motes.scale_amount_curve = _twinkle_curve()
	motes.color_ramp = _star_gradient()
	add_child(motes)
	motes.emitting = true

func _play() -> void:
	# Luồng sáng vàng dịu hạ xuống rồi tan mềm
	var beam_tw := create_tween()
	beam_tw.tween_method(func(v: float): _beam_mat.set_shader_parameter("drop_progress", v), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	beam_tw.parallel().tween_method(func(v: float): _beam_mat.set_shader_parameter("alpha", v), 0.0, 1.0, 0.20)
	beam_tw.tween_interval(0.55)
	beam_tw.tween_method(func(v: float): _beam_mat.set_shader_parameter("alpha", v), 1.0, 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	beam_tw.parallel().tween_property(_beam_mesh, "scale", Vector3(0.65, 1.0, 0.65), 0.65)

	# Hào quang mềm phía sau nhân vật + ánh đèn vàng ấm vừa phải
	var burst_tw := create_tween()
	burst_tw.tween_method(func(v: float): _burst_mat.set_shader_parameter("alpha", v), 0.0, 1.0, 0.14)
	burst_tw.parallel().tween_property(_burst_mesh, "scale", Vector3.ONE * 1.15, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst_tw.parallel().tween_property(_light, "light_energy", 2.4, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst_tw.tween_interval(0.25)
	burst_tw.tween_method(func(v: float): _burst_mat.set_shader_parameter("alpha", v), 1.0, 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	burst_tw.parallel().tween_property(_burst_mesh, "scale", Vector3.ONE * 1.45, 0.65)
	burst_tw.parallel().tween_property(_light, "light_energy", 0.0, 0.90).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Quầng sáng + vòng năng lượng mềm lan rộng dưới chân
	var ring_tw := create_tween()
	ring_tw.tween_method(func(v: float): _ring_mat.set_shader_parameter("alpha", v), 0.0, 1.0, 0.14)
	ring_tw.parallel().tween_method(func(v: float): _ring_mat.set_shader_parameter("progress", v), 0.0, 1.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ring_tw.tween_method(func(v: float): _ring_mat.set_shader_parameter("alpha", v), 1.0, 0.0, 0.35)

	get_tree().create_timer(1.85).timeout.connect(queue_free)

## Vẽ texture sao 4 cánh lấp lánh (✦) sắc nét
func _make_star_tex() -> ImageTexture:
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var ax := absf(u)
			var ay := absf(v)
			var r := sqrt(u * u + v * v)
			# 4 tia sao mảnh nhọn dọc theo trục X và Y + lõi sáng tròn nhỏ ở giữa
			var ray_h := exp(-ay * 14.0) * exp(-ax * 2.4)
			var ray_v := exp(-ax * 14.0) * exp(-ay * 2.4)
			var core := exp(-r * r * 18.0)
			var a := clampf((core + (ray_h + ray_v) * 0.95) * (1.0 - smoothstep(0.82, 1.0, r)), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.98, 0.88, a))
	return ImageTexture.create_from_image(img)

func _make_glow_orb_tex() -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var glow := clampf(exp(-r * r * 5.2) * (1.0 - smoothstep(0.75, 1.0, r)), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.95, 0.72, glow))
	return ImageTexture.create_from_image(img)

func _twinkle_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.25))
	c.add_point(Vector2(0.22, 1.0))
	c.add_point(Vector2(0.70, 0.75))
	c.add_point(Vector2(1.0, 0.0))
	return c

func _star_gradient() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.30, 0.80, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 0.99, 0.86, 0.95),
		Color(1.0, 0.88, 0.45, 0.92),
		Color(0.96, 0.70, 0.20, 0.55),
		Color(0.92, 0.58, 0.14, 0.0),
	])
	return g
