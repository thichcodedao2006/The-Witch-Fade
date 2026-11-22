@tool
extends EditorScript

## Dựng thác nước: res://assets/meshes/waterfall_mesh.tres + res://scenes/objects/waterfall/waterfall.tscn
## Mesh cong: rộng 6 m, cao 16 m, đỉnh ở y = 16 (z ≈ -5), chân ở y = 0 (z ≈ 6.2).
## UV.y = 0 ở đỉnh, 1 ở chân (shader dựa vào đó để đặt bọt).
##
## Chạy: mở file trong Script Editor, File | Run (Ctrl + Shift + X).

const MESH_PATH := "res://assets/meshes/waterfall_mesh.tres"
const SCENE_PATH := "res://scenes/objects/waterfall/waterfall.tscn"
const SHADER_PATH := "res://assets/shaders/world/waterfall.gdshader"
const RING_SHADER_PATH := "res://assets/shaders/world/waterfall_foam_ring.gdshader"

const WIDTH := 6.0
const X_SEGMENTS := 16
const Y_SEGMENTS := 48
## (độ cao y, z) dọc theo thác, từ đỉnh xuống chân
const PROFILE := [
	Vector2(16.0, -5.0), Vector2(15.5, -3.0), Vector2(14.5, -1.8), Vector2(13.0, -0.8),
	Vector2(10.0, 0.8), Vector2(7.0, 2.2), Vector2(3.5, 3.8), Vector2(1.2, 5.0), Vector2(0.0, 6.2),
]


func _run() -> void:
	run_build()


static func run_build() -> void:
	var mesh := _build_mesh()
	ResourceSaver.save(mesh, MESH_PATH)
	mesh.take_over_path(MESH_PATH)

	var noise_tex := _noise_texture(42, 0.04)
	var root := Node3D.new()
	root.name = "Waterfall"

	# 1. Dòng nước
	var stream := MeshInstance3D.new()
	stream.name = "WaterStream"
	stream.mesh = mesh
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.material_override = _shader_material(SHADER_PATH, {
		"color_top": Color(0.56, 0.79, 0.94), "color_mid": Color(0.333, 0.537, 0.827),
		"color_deep": Color(0.17, 0.36, 0.66), "color_foam": Color(0.976, 0.996, 1.0),
		"color_rim": Color(0.80, 0.93, 1.0),
		"flow_speed": 0.35, "distortion_strength": 0.035,
		"body_scale": Vector2(1.2, 0.45), "body_contrast": 0.85,
		"streak_scale": Vector2(3.0, 0.22), "streak_threshold": 0.64,
		"streak_softness": 0.1, "streak_opacity": 0.7,
		"top_foam_size": 0.12, "bottom_foam_size": 0.16, "side_foam_size": 0.035,
		"foam_softness": 0.08,
		"rim_strength": 0.2, "rim_power": 3.0, "emission_strength": 0.08,
		"wave_height": 0.06, "wave_frequency": 5.0,
		"noise_texture": noise_tex,
	})
	_add(root, stream)

	# 2. Vòng bọt loang trên mặt nước chân thác
	var ring := MeshInstance3D.new()
	ring.name = "BaseFoamRing"
	ring.position = Vector3(0.0, 0.05, 6.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.0, 7.0)
	ring.mesh = plane
	var ring_mat := _shader_material(RING_SHADER_PATH, {
		"color_foam": Color(0.976, 0.996, 1.0), "opacity": 0.8, "flow_speed": 0.18,
		"inner_radius": 0.05, "outer_radius": 0.95, "softness": 0.12,
		"noise_texture": noise_tex,
	})
	ring_mat.render_priority = 21   # vẽ sau mặt biển (sea_water dùng 20)
	ring.material_override = ring_mat
	_add(root, ring)

	# 3. Hạt: bọt bắn ở chân thác, sương mờ, bọt tràn ở đỉnh
	var soft_dot := _soft_dot_texture()
	_add(root, _particles("BaseSplash", Vector3(0.0, 0.2, 5.8), 48, 1.0, soft_dot, 0.6, {
		"box": Vector3(2.5, 0.1, 0.4), "dir": Vector3(0.0, 1.0, 0.3), "spread": 35.0,
		"vel": Vector2(1.5, 3.0), "gravity": Vector3(0.0, -6.0, 0.0),
		"scale": Vector2(0.6, 1.2), "alpha": 0.95,
	}))
	_add(root, _particles("BaseMist", Vector3(0.0, 0.5, 5.8), 24, 3.0, soft_dot, 2.2, {
		"box": Vector3(3.0, 0.2, 1.0), "dir": Vector3(0.0, 1.0, 0.2), "spread": 45.0,
		"vel": Vector2(0.3, 0.8), "gravity": Vector3(0.0, 0.2, 0.0),
		"scale": Vector2(1.0, 2.0), "alpha": 0.4,
	}))
	_add(root, _particles("TopLedgeSplash", Vector3(0.0, 14.8, -2.0), 14, 0.8, soft_dot, 0.35, {
		"box": Vector3(2.5, 0.05, 0.1), "dir": Vector3(0.0, 0.3, 1.0), "spread": 25.0,
		"vel": Vector2(0.5, 1.2), "gravity": Vector3(0.0, -6.0, 0.0),
		"scale": Vector2(0.4, 0.8), "alpha": 0.9,
	}))

	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, SCENE_PATH)
	print("Waterfall: mesh %s, scene %s (err %d)" % [mesh.get_aabb(), SCENE_PATH, err])
	root.free()


static func _add(root: Node3D, node: Node3D) -> void:
	root.add_child(node)
	node.owner = root


static func _sample_profile(t: float) -> Vector2:
	var p := t * float(PROFILE.size() - 1)
	var i0 := int(floor(p))
	var i1 := mini(i0 + 1, PROFILE.size() - 1)
	var f := p - float(i0)
	return (PROFILE[i0] as Vector2).lerp(PROFILE[i1], f * f * (3.0 - 2.0 * f))


static func _build_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = []
	for row in Y_SEGMENTS + 1:
		pts.append(_sample_profile(float(row) / Y_SEGMENTS))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in Y_SEGMENTS + 1:
		var a: Vector2 = pts[maxi(row - 1, 0)]
		var b: Vector2 = pts[mini(row + 1, Y_SEGMENTS)]
		var tangent := Vector3(0.0, b.x - a.x, b.y - a.y).normalized()   # hướng chảy xuống
		var normal := tangent.cross(Vector3.RIGHT).normalized()          # hướng ra ngoài vách
		for col in X_SEGMENTS + 1:
			var u := float(col) / X_SEGMENTS
			var arch := (1.0 - pow((u - 0.5) * 2.0, 2.0)) * 0.4             # giữa phồng ra
			verts.append(Vector3(lerpf(-WIDTH * 0.5, WIDTH * 0.5, u), pts[row].x, pts[row].y) + normal * arch)
			normals.append(normal)
			uvs.append(Vector2(u, float(row) / Y_SEGMENTS))
	for row in Y_SEGMENTS:
		for col in X_SEGMENTS:
			var i0 := row * (X_SEGMENTS + 1) + col
			var i2 := i0 + X_SEGMENTS + 1
			indices.append_array([i0, i0 + 1, i2, i0 + 1, i2 + 1, i2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _noise_texture(seed: int, frequency: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed
	noise.frequency = frequency
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.generate_mipmaps = true
	return tex


static func _shader_material(path: String, params: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(path)
	for key in params:
		mat.set_shader_parameter(key, params[key])
	return mat


## Chấm tròn trắng mờ dần ra mép.
static func _soft_dot_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


static func _particles(name: String, pos: Vector3, amount: int, lifetime: float,
		tex: Texture2D, quad_size: float, p: Dictionary) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = p["box"]
	pm.direction = p["dir"]
	pm.spread = p["spread"]
	pm.initial_velocity_min = p["vel"].x
	pm.initial_velocity_max = p["vel"].y
	pm.gravity = p["gravity"]
	pm.scale_min = p["scale"].x
	pm.scale_max = p["scale"].y
	pm.lifetime_randomness = 0.3

	# hiện nhanh rồi nhạt dần
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, p["alpha"]))
	fade.add_point(0.6, Color(1, 1, 1, p["alpha"] * 0.6))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp

	# lớn dần theo thời gian
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 1.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.render_priority = 22
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_size, quad_size)
	quad.material = mat

	var parts := GPUParticles3D.new()
	parts.name = name
	parts.position = pos
	parts.amount = amount
	parts.lifetime = lifetime
	parts.process_material = pm
	parts.draw_pass_1 = quad
	parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return parts
