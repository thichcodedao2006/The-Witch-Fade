@tool
extends EditorScript

## Dựng bộ mesh & scene Trụ Checkpoint (Waystone Shrine theo ảnh mẫu) tối ưu gọn nhẹ (~800 tris):
##   - res://assets/meshes/checkpoint/checkpoint_pillar_base.tres      (660 tris, 1 surface)
##   - res://assets/meshes/checkpoint/checkpoint_pillar_capstone.tres  (132 tris, 1 surface)
##   - res://assets/meshes/checkpoint/checkpoint_pillar_crystal.tres   (24 tris, 1 surface)
##   - res://assets/meshes/checkpoint/tex_checkpoint_sparkle.tres      (32×32 pixel-art sao 4 cánh)
##   - res://scenes/objects/checkpoint/checkpoint_pillar.tscn          (tích hợp sẵn RestPoint + Visual 2 trạng thái)
##
## Vật liệu đá chống cảm giác "nhựa":
##   - Tái sử dụng trực tiếp T_RockTrim_BaseColor.png (vùng đá phiến nhám không đường gạch)
##     kết hợp T_Plaster_Normal.png (vân rỗ/nứt đá liền mạch) + T_Plaster_ORM.png (roughness/AO),
##     roughness = 0.96, metallic_specular = 0.06, TEXTURE_FILTER_NEAREST, flat facet normals + vertex AO.
##
## Cách chạy lại trong Godot Editor: mở file trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/checkpoint"
const SCENE_DIR := "res://scenes/objects/checkpoint"
const SCENE_PATH := "res://scenes/objects/checkpoint/checkpoint_pillar.tscn"

const TEX_STONE_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png"
const TEX_STONE_NORMAL := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_Normal.png"
const TEX_STONE_ORM := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_ORM.png"
const TEX_SPARKLE_PATH := "res://assets/meshes/checkpoint/tex_checkpoint_sparkle.tres"

const REST_POINT_SCRIPT := "res://scripts/objects/rest_point.gd"
const VISUAL_SCRIPT := "res://scripts/objects/checkpoint_pillar_visual.gd"
const INTERACTABLE_SCRIPT := "res://scripts/area/interactable.gd"


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENE_DIR))

	var tex_stone := load(TEX_STONE_ALBEDO) as Texture2D
	var tex_normal := load(TEX_STONE_NORMAL) as Texture2D
	var tex_orm := load(TEX_STONE_ORM) as Texture2D
	assert(tex_stone != null, "Không load được T_RockTrim_BaseColor.png")
	assert(tex_normal != null, "Không load được T_Plaster_Normal.png")

	var tex_sparkle := _ensure_sparkle_texture(TEX_SPARKLE_PATH)

	var mat_stone := _make_stone_material(tex_stone, tex_normal, tex_orm)
	var mat_crystal := _make_crystal_material()

	var base_mesh := _build_base_mesh(mat_stone)
	var capstone_mesh := _build_capstone_mesh(mat_stone)
	var crystal_mesh := _build_crystal_mesh(mat_crystal)

	base_mesh = _save_mesh(base_mesh, MESH_DIR + "/checkpoint_pillar_base.tres")
	capstone_mesh = _save_mesh(capstone_mesh, MESH_DIR + "/checkpoint_pillar_capstone.tres")
	crystal_mesh = _save_mesh(crystal_mesh, MESH_DIR + "/checkpoint_pillar_crystal.tres")

	var root := _assemble_scene(base_mesh, capstone_mesh, crystal_mesh, mat_crystal, tex_sparkle)

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	assert(pack_err == OK, "pack() thất bại: %d" % pack_err)
	var save_err := ResourceSaver.save(packed, SCENE_PATH)
	assert(save_err == OK, "Lưu scene thất bại: %d" % save_err)

	var tris_base := _count_tris(base_mesh)
	var tris_cap := _count_tris(capstone_mesh)
	var tris_cry := _count_tris(crystal_mesh)
	print("CheckpointPillar: đã dựng %s | tris: base=%d, capstone=%d, crystal=%d (tổng=%d) | base AABB=%s" % [
		SCENE_PATH, tris_base, tris_cap, tris_cry, tris_base + tris_cap + tris_cry, base_mesh.get_aabb()
	])
	root.free()


# ==============================================================================
# 1. VẬT LIỆU ĐÁ NHÁM TỰ NHIÊN (KHÔNG BÓNG NHỰA) + TINH THỂ + HẠT SAO
# ==============================================================================

static func _make_stone_material(albedo_tex: Texture2D, normal_tex: Texture2D, orm_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Checkpoint_CarvedStone"
	mat.vertex_color_use_as_albedo = true
	# Tông xám đá trung cổ hơi ấm nhẹ, kết hợp vertex color AO + edge wear
	mat.albedo_color = Color(1.08, 1.06, 1.02, 1.0)
	mat.albedo_texture = albedo_tex
	# Tắt hẳn bóng nhựa: metallic = 0, specular rất thấp, roughness gần 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.06
	mat.roughness = 0.96
	if orm_tex != null:
		mat.roughness_texture = orm_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.ao_enabled = true
		mat.ao_texture = orm_tex
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.28
	# Normal map đá rỗ/nứt liền mạch làm vỡ mặt phẳng nhẵn
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = 1.25
	# Lọc Nearest đồng bộ phong cách 480×270 của game
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_crystal_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Checkpoint_Crystal"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.98, 0.69, 0.18, 1.0)
	mat.metallic = 0.05
	mat.metallic_specular = 0.65
	mat.roughness = 0.18
	mat.emission_enabled = true
	mat.emission = Color(0.99, 0.76, 0.30, 1.0)
	mat.emission_energy_multiplier = 0.78
	return mat


static func _ensure_sparkle_texture(save_path: String) -> Texture2D:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var ax := absf(px)
			var ay := absf(py)
			var d := sqrt(px * px + py * py)
			var ray_x := exp(-ay * 9.5) * maxf(0.0, 1.0 - ax * 1.05)
			var ray_y := exp(-ax * 9.5) * maxf(0.0, 1.0 - ay * 1.05)
			var core := exp(-d * 4.2)
			var alpha := clampf(ray_x + ray_y + core * 0.92, 0.0, 1.0)
			if alpha < 0.06:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			else:
				# Lượng tử hóa nhẹ cho khớp phong cách pixel 480×270
				var q: float = floorf(alpha * 5.0 + 0.5) / 5.0
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(q, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	var err := ResourceSaver.save(tex, save_path)
	assert(err == OK, "Lưu texture sparkle thất bại (%s): %d" % [save_path, err])
	tex.take_over_path(save_path)
	var loaded := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D
	return loaded if loaded != null else tex


# ==============================================================================
# 2. DỰNG HÌNH KHỐI ĐÁ VÁT CẠNH NHÁM TỰ NHIÊN (~800 TRIS TỔNG)
# ==============================================================================

static func _build_base_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Bệ vuông chính (1.14 × 1.14 m, cao 0.44 m)
	_add_beveled_stone(st, Vector3(0.0, 0.22, 0.0), Vector3(1.14, 0.44, 1.14),
		0.052, 0.96, Vector3.ZERO, 0.015, 11.0,
		Color(0.54, 0.55, 0.58), Color(0.92, 0.91, 0.89), 1.16)

	# 2. 3 viên đá nhỏ rơi rời quanh chân đế (không bụi cỏ — dùng chung mọi vùng Ngũ Hành)
	_add_beveled_stone(st, Vector3(0.46, 0.095, 0.56), Vector3(0.36, 0.19, 0.28),
		0.032, 0.95, Vector3(0.0, 0.22, -0.03), 0.012, 21.0,
		Color(0.55, 0.56, 0.58), Color(0.96, 0.94, 0.91), 1.18)
	_add_beveled_stone(st, Vector3(-0.60, 0.075, 0.32), Vector3(0.26, 0.15, 0.23),
		0.028, 0.94, Vector3(0.04, -0.34, 0.0), 0.011, 27.0,
		Color(0.54, 0.55, 0.57), Color(0.91, 0.90, 0.88), 1.16)
	_add_beveled_stone(st, Vector3(0.56, 0.070, -0.46), Vector3(0.25, 0.14, 0.22),
		0.026, 0.95, Vector3(0.0, 0.48, 0.0), 0.010, 33.0,
		Color(0.52, 0.53, 0.56), Color(0.88, 0.88, 0.86), 1.15)

	# 3. Thân lõi giật cấp + mâm đá đỡ tinh thể (y = 0.44 .. 0.97 m)
	_add_beveled_stone(st, Vector3(0.0, 0.58, 0.0), Vector3(0.66, 0.28, 0.66),
		0.030, 0.99, Vector3.ZERO, 0.008, 41.0,
		Color(0.50, 0.52, 0.56), Color(0.76, 0.77, 0.80), 1.10)
	_add_beveled_stone(st, Vector3(0.0, 0.83, 0.0), Vector3(0.76, 0.22, 0.76),
		0.036, 0.97, Vector3.ZERO, 0.009, 47.0,
		Color(0.66, 0.67, 0.70), Color(0.98, 0.96, 0.93), 1.18)
	_add_beveled_stone(st, Vector3(0.0, 0.945, 0.0), Vector3(0.36, 0.055, 0.36),
		0.014, 0.92, Vector3.ZERO, 0.004, 53.0,
		Color(0.58, 0.60, 0.64), Color(0.86, 0.85, 0.84), 1.14)

	# 4. 4 trụ đá góc ghép 2 tầng (y = 0.42 .. 1.135 m, khe ngang vát rãnh)
	var corners := [
		{"pos": Vector2(-0.35,  0.35), "yaw":  0.04, "tilt": -0.02, "seed": 61.0, "tint": Color(0.98, 0.98, 1.00)},
		{"pos": Vector2( 0.35,  0.35), "yaw": -0.05, "tilt":  0.02, "seed": 67.0, "tint": Color(1.02, 1.00, 0.98)},
		{"pos": Vector2( 0.35, -0.35), "yaw":  0.03, "tilt":  0.02, "seed": 73.0, "tint": Color(0.96, 0.97, 0.99)},
		{"pos": Vector2(-0.35, -0.35), "yaw": -0.04, "tilt": -0.02, "seed": 79.0, "tint": Color(1.00, 0.99, 0.97)},
	]
	for c in corners:
		var p: Vector2 = c["pos"]
		var yw: float = c["yaw"]
		var tl: float = c["tilt"]
		var sd: float = c["seed"]
		var tn: Color = c["tint"]
		# Tầng dưới trụ góc
		_add_beveled_stone(st, Vector3(p.x, 0.59, p.y), Vector3(0.25, 0.34, 0.25),
			0.028, 0.98, Vector3(0.0, yw, tl), 0.010, sd,
			Color(0.56, 0.58, 0.61) * tn, Color(0.88, 0.88, 0.87) * tn, 1.16)
		# Tầng trên trụ góc
		_add_beveled_stone(st, Vector3(p.x * 1.01, 0.945, p.y * 1.01), Vector3(0.265, 0.38, 0.265),
			0.032, 0.96, Vector3(tl, -yw * 0.8, 0.0), 0.011, sd + 3.0,
			Color(0.66, 0.68, 0.71) * tn, Color(1.00, 0.98, 0.95) * tn, 1.20)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


static func _build_capstone_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 mảnh đá chóp vỡ ghép khít hình vòm nhọn giống ảnh mẫu (gốc local tại tâm vòm):
	#   - Khi Ngủ (y = 1.38): 2 mảnh má hạ khép lên 4 trụ góc (y = 1.135)
	#   - Khi Kích hoạt (y = 1.82): vòm đá ôm sát đỉnh tinh thể, đỉnh chóp cao ~2.22 m
	_add_beveled_stone(st, Vector3(-0.01, 0.15, 0.0), Vector3(0.45, 0.33, 0.44),
		0.036, 0.95, Vector3(0.0, 0.03, 0.56), 0.013, 91.0,
		Color(0.68, 0.70, 0.74), Color(1.04, 1.02, 0.98), 1.22)
	_add_beveled_stone(st, Vector3(-0.22, -0.09, 0.01), Vector3(0.26, 0.29, 0.45),
		0.030, 0.96, Vector3(0.0, -0.04, -0.10), 0.011, 97.0,
		Color(0.62, 0.64, 0.68), Color(0.96, 0.94, 0.91), 1.18)
	_add_beveled_stone(st, Vector3(0.20, -0.06, -0.01), Vector3(0.26, 0.31, 0.45),
		0.030, 0.95, Vector3(0.0, 0.05, 0.42), 0.011, 103.0,
		Color(0.64, 0.66, 0.70), Color(0.98, 0.96, 0.93), 1.18)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


static func _build_crystal_mesh(mat_crystal: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Tinh thể kim cương 8 mặt sắc nét giống hệt ảnh mẫu (8 tris, giữ rõ từng mặt sáng/tối)
	var r := 0.245
	var y_top := 0.305
	var y_bot := -0.285

	var ring: Array[Vector3] = []
	for i in 4:
		var ang := float(i) * PI * 0.5 + PI * 0.25
		ring.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))

	var apex_t := Vector3(0.0, y_top, 0.0)
	var apex_b := Vector3(0.0, y_bot, 0.0)
	# Tương phản mặt trên sáng rực vs mặt dưới hổ phách đậm để khối kim cương không bị cháy trắng bệt
	var upper_shades := [
		Color(1.25, 1.18, 0.95),
		Color(1.00, 0.90, 0.68),
		Color(0.82, 0.70, 0.46),
		Color(1.12, 1.02, 0.78),
	]
	var lower_shades := [
		Color(0.62, 0.44, 0.20),
		Color(0.45, 0.28, 0.12),
		Color(0.36, 0.22, 0.10),
		Color(0.54, 0.36, 0.16),
	]

	for i in 4:
		var j := (i + 1) % 4
		var mid_dir := (ring[i] + ring[j]).normalized()
		var cu: Color = upper_shades[i]
		var cl: Color = lower_shades[i]
		_emit_tri(st, ring[i], ring[j], apex_t,
			Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 0.0),
			cu * 0.92, cu * 0.92, cu * 1.12, Vector3(mid_dir.x, 0.68, mid_dir.z))
		_emit_tri(st, apex_b, ring[i], ring[j],
			Vector2(0.5, 1.0), Vector2(0.0, 0.5), Vector2(1.0, 0.5),
			cl * 0.78, cl * 1.10, cl * 1.10, Vector3(mid_dir.x, -0.68, mid_dir.z))

	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_crystal)
	return mesh


# ==============================================================================
# 3. HÀM DỰNG KHỐI ĐÁ VÁT 26 MẶT KÍN (WATERTIGHT) + UV VÙNG ĐÁ NHÁM KHÔNG ĐƯỜNG GẠCH
# ==============================================================================

static func _add_beveled_stone(
		st: SurfaceTool,
		center: Vector3,
		size: Vector3,
		bevel: float,
		top_taper: float,
		rot_rad: Vector3,
		wobble: float,
		seed_val: float,
		col_bot: Color,
		col_top: Color,
		edge_boost: float) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var b := minf(bevel, minf(hx, minf(hy, hz)) * 0.34)
	var basis := Basis.from_euler(rot_rad)

	# Mỗi khối chọn một khung con riêng trong dải đá phiến mịn giữa của T_RockTrim_BaseColor
	# (u ∈ [0.05..0.44] hoặc [0.55..0.94], v ∈ [0.36..0.48]) → hoàn toàn không bị lằn gạch lặp!
	var use_right_slab := _hash(seed_val, 1.0, 2.0, 3.0) > 0.0
	var u_min := 0.55 if use_right_slab else 0.05
	var u_span := 0.36
	var v_min := 0.365
	var v_span := 0.115
	var u_jitter := (_hash(seed_val, 5.0, 7.0, 11.0) * 0.5 + 0.5) * 0.04

	# Tính trước 24 đỉnh góc (8 cụm góc × 3 trục) để các mặt liền kín hoàn toàn
	var verts: Dictionary = {}
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var tap := top_taper if iy > 0 else 1.0
				var jx := _hash(float(ix), float(iy), float(iz), seed_val + 1.1) * wobble
				var jy := _hash(float(ix), float(iy), float(iz), seed_val + 3.7) * wobble * 0.65
				var jz := _hash(float(ix), float(iy), float(iz), seed_val + 7.3) * wobble
				var px := Vector3(float(ix) * hx * tap + jx, float(iy) * (hy - b) + jy, float(iz) * (hz - b) * tap + jz)
				var py := Vector3(float(ix) * (hx - b) * tap + jx, float(iy) * hy + jy, float(iz) * (hz - b) * tap + jz)
				var pz := Vector3(float(ix) * (hx - b) * tap + jx, float(iy) * (hy - b) + jy, float(iz) * hz * tap + jz)
				verts[_vkey(ix, iy, iz, 0)] = center + basis * px
				verts[_vkey(ix, iy, iz, 1)] = center + basis * py
				verts[_vkey(ix, iy, iz, 2)] = center + basis * pz

	var uv_box := func(u_frac: float, v_frac: float) -> Vector2:
		return Vector2(u_min + u_jitter + clampf(u_frac, 0.0, 1.0) * u_span, v_min + clampf(v_frac, 0.0, 1.0) * v_span)

	var vcol := func(iy: int, boost: float) -> Color:
		var c := col_top if iy > 0 else col_bot
		return Color(minf(1.25, c.r * boost), minf(1.25, c.g * boost), minf(1.25, c.b * boost), 1.0)

	# --- 6 mặt chính ---
	for ix in [-1, 1]:
		var d := (basis * Vector3(float(ix), 0.0, 0.0)).normalized()
		_emit_quad(st,
			verts[_vkey(ix, -1, -1, 0)], verts[_vkey(ix, 1, -1, 0)],
			verts[_vkey(ix, 1, 1, 0)], verts[_vkey(ix, -1, 1, 0)],
			uv_box.call(0.0, 1.0), uv_box.call(0.0, 0.0), uv_box.call(1.0, 0.0), uv_box.call(1.0, 1.0),
			vcol.call(-1, 1.0), vcol.call(1, 1.0), vcol.call(1, 1.0), vcol.call(-1, 1.0), d)

	for iy in [-1, 1]:
		var d := (basis * Vector3(0.0, float(iy), 0.0)).normalized()
		var c: Color = vcol.call(iy, 1.06 if iy > 0 else 0.72)
		_emit_quad(st,
			verts[_vkey(-1, iy, -1, 1)], verts[_vkey(-1, iy, 1, 1)],
			verts[_vkey(1, iy, 1, 1)], verts[_vkey(1, iy, -1, 1)],
			uv_box.call(0.0, 0.0), uv_box.call(0.0, 1.0), uv_box.call(1.0, 1.0), uv_box.call(1.0, 0.0),
			c, c, c, c, d)

	for iz in [-1, 1]:
		var d := (basis * Vector3(0.0, 0.0, float(iz))).normalized()
		_emit_quad(st,
			verts[_vkey(-1, -1, iz, 2)], verts[_vkey(1, -1, iz, 2)],
			verts[_vkey(1, 1, iz, 2)], verts[_vkey(-1, 1, iz, 2)],
			uv_box.call(0.0, 1.0), uv_box.call(1.0, 1.0), uv_box.call(1.0, 0.0), uv_box.call(0.0, 0.0),
			vcol.call(-1, 1.0), vcol.call(-1, 1.0), vcol.call(1, 1.0), vcol.call(1, 1.0), d)

	# --- 12 dải vát cạnh (mép mòn khô sáng nhẹ giống đá chạm tay) ---
	for iy in [-1, 1]:
		for iz in [-1, 1]:
			var d := (basis * Vector3(0.0, float(iy), float(iz))).normalized()
			var c: Color = vcol.call(iy, edge_boost if iy > 0 else 0.88)
			_emit_quad(st,
				verts[_vkey(-1, iy, iz, 1)], verts[_vkey(1, iy, iz, 1)],
				verts[_vkey(1, iy, iz, 2)], verts[_vkey(-1, iy, iz, 2)],
				uv_box.call(0.05, 0.12), uv_box.call(0.95, 0.12), uv_box.call(0.95, 0.24), uv_box.call(0.05, 0.24),
				c, c, c, c, d)

	for ix in [-1, 1]:
		for iz in [-1, 1]:
			var d := (basis * Vector3(float(ix), 0.0, float(iz))).normalized()
			_emit_quad(st,
				verts[_vkey(ix, -1, iz, 0)], verts[_vkey(ix, 1, iz, 0)],
				verts[_vkey(ix, 1, iz, 2)], verts[_vkey(ix, -1, iz, 2)],
				uv_box.call(0.15, 0.90), uv_box.call(0.15, 0.10), uv_box.call(0.28, 0.10), uv_box.call(0.28, 0.90),
				vcol.call(-1, edge_boost * 0.94), vcol.call(1, edge_boost), vcol.call(1, edge_boost), vcol.call(-1, edge_boost * 0.94), d)

	for ix in [-1, 1]:
		for iy in [-1, 1]:
			var d := (basis * Vector3(float(ix), float(iy), 0.0)).normalized()
			var c: Color = vcol.call(iy, edge_boost if iy > 0 else 0.88)
			_emit_quad(st,
				verts[_vkey(ix, iy, -1, 0)], verts[_vkey(ix, iy, 1, 0)],
				verts[_vkey(ix, iy, 1, 1)], verts[_vkey(ix, iy, -1, 1)],
				uv_box.call(0.05, 0.72), uv_box.call(0.95, 0.72), uv_box.call(0.95, 0.84), uv_box.call(0.05, 0.84),
				c, c, c, c, d)

	# --- 8 tam giác vát góc ---
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var d := (basis * Vector3(float(ix), float(iy), float(iz))).normalized()
				var c: Color = vcol.call(iy, edge_boost * 1.03 if iy > 0 else 0.86)
				_emit_tri(st,
					verts[_vkey(ix, iy, iz, 0)], verts[_vkey(ix, iy, iz, 1)], verts[_vkey(ix, iy, iz, 2)],
					uv_box.call(0.45, 0.45), uv_box.call(0.55, 0.45), uv_box.call(0.50, 0.55),
					c, c, c, d)


static func _vkey(ix: int, iy: int, iz: int, axis: int) -> int:
	return ((ix + 1) * 9 + (iy + 1) * 3 + (iz + 1)) * 4 + axis


static func _hash(x: float, y: float, z: float, s: float) -> float:
	var n: float = sin(x * 127.1 + y * 311.7 + z * 74.7 + s * 19.19) * 43758.5453
	return (n - floorf(n)) * 2.0 - 1.0


static func _emit_quad(
		st: SurfaceTool,
		p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2,
		c0: Color, c1: Color, c2: Color, c3: Color,
		out_dir: Vector3) -> void:
	_emit_tri(st, p0, p1, p2, uv0, uv1, uv2, c0, c1, c2, out_dir)
	_emit_tri(st, p0, p2, p3, uv0, uv2, uv3, c0, c2, c3, out_dir)


static func _emit_tri(
		st: SurfaceTool,
		p0: Vector3, p1: Vector3, p2: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2,
		c0: Color, c1: Color, c2: Color,
		out_dir: Vector3) -> void:
	# Lưu ý Godot dùng clockwise winding cho front-face: (p2 - p0).cross(p1 - p0) hướng ra ngoài
	var a := p0
	var b := p1
	var c := p2
	var ua := uv0
	var ub := uv1
	var uc := uv2
	var ca := c0
	var cb := c1
	var cc := c2
	var face_n := (c - a).cross(b - a)
	if face_n.dot(out_dir) < 0.0:
		var tmp_p := b
		b = c
		c = tmp_p
		var tmp_u := ub
		ub = uc
		uc = tmp_u
		var tmp_c := cb
		cb = cc
		cc = tmp_c

	# Flat facet shading (smooth_group = -1) giữ nét chạm đục đá cứng cáp, không bóng nhựa
	st.set_smooth_group(-1)
	st.set_color(ca)
	st.set_uv(ua)
	st.add_vertex(a)

	st.set_smooth_group(-1)
	st.set_color(cb)
	st.set_uv(ub)
	st.add_vertex(b)

	st.set_smooth_group(-1)
	st.set_color(cc)
	st.set_uv(uc)
	st.add_vertex(c)


# ==============================================================================
# 4. LẮP RÁP SCENE CHECKPOINT HOÀN CHỈNH (RestPoint + CheckpointPillarVisual)
# ==============================================================================

static func _assemble_scene(
		base_mesh: ArrayMesh,
		capstone_mesh: ArrayMesh,
		crystal_mesh: ArrayMesh,
		mat_crystal: StandardMaterial3D,
		tex_sparkle: Texture2D) -> Node3D:
	var root := Node3D.new()
	root.name = "CheckpointPillar"
	var rest_script := load(REST_POINT_SCRIPT)
	assert(rest_script != null, "Không load được rest_point.gd")
	root.set_script(rest_script)
	root.set(&"prompt_text", "Nghỉ ngơi")

	# --- Nhóm hình ảnh + script hiệu ứng 2 trạng thái ---
	var visuals := Node3D.new()
	visuals.name = "Visuals"
	var vis_script := load(VISUAL_SCRIPT)
	assert(vis_script != null, "Không load được checkpoint_pillar_visual.gd")
	visuals.set_script(vis_script)
	_add(root, visuals, root)

	var base_mi := MeshInstance3D.new()
	base_mi.name = "StoneBase"
	base_mi.mesh = base_mesh
	base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(visuals, base_mi, root)

	var cap_mi := MeshInstance3D.new()
	cap_mi.name = "FloatingCapstone"
	cap_mi.mesh = capstone_mesh
	# Đặt sẵn dáng Kích hoạt trong Editor cho dễ nhận diện; runtime _ready() tự khớp WorldState
	cap_mi.position = Vector3(0.0, 1.82, 0.0)
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(visuals, cap_mi, root)

	var cry_mi := MeshInstance3D.new()
	cry_mi.name = "DiamondCrystal"
	cry_mi.mesh = crystal_mesh
	cry_mi.position = Vector3(0.0, 1.39, 0.0)
	cry_mi.material_override = mat_crystal.duplicate()
	cry_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(visuals, cry_mi, root)

	var light := OmniLight3D.new()
	light.name = "CrystalLight"
	light.position = Vector3(0.0, 1.39, 0.0)
	light.light_color = Color(1.0, 0.72, 0.26)
	light.light_energy = 1.65
	light.omni_range = 5.5
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	_add(visuals, light, root)

	var sparkles := _make_sparkles_node(tex_sparkle)
	_add(visuals, sparkles, root)

	var ring := _make_pulse_ring_node()
	_add(visuals, ring, root)

	# --- Collider chặn vật lý (Layer 1 = world) ---
	var blocker := StaticBody3D.new()
	blocker.name = "BlockerBody"
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	_add(root, blocker, root)

	var block_shape := BoxShape3D.new()
	block_shape.size = Vector3(1.18, 1.60, 1.18)
	var block_col := CollisionShape3D.new()
	block_col.name = "CollisionShape3D"
	block_col.shape = block_shape
	block_col.position = Vector3(0.0, 0.80, 0.0)
	_add(blocker, block_col, root)

	# --- Điểm hiển thị gợi ý tương tác trên đỉnh trụ ---
	var prompt_pt := Marker3D.new()
	prompt_pt.name = "PromptPoint"
	prompt_pt.position = Vector3(0.0, 2.45, 0.0)
	_add(root, prompt_pt, root)

	# --- Vùng tương tác (Layer 7 = interactable → bitmask 64) ---
	var inter := Area3D.new()
	inter.name = "Interactable"
	inter.collision_layer = 64
	inter.collision_mask = 0
	var inter_script := load(INTERACTABLE_SCRIPT)
	assert(inter_script != null, "Không load được interactable.gd")
	inter.set_script(inter_script)
	inter.set(&"prompt_text", "Nghỉ ngơi")
	_add(root, inter, root)
	inter.set(&"prompt_marker", prompt_pt)

	var inter_shape := CylinderShape3D.new()
	inter_shape.radius = 1.95
	inter_shape.height = 2.0
	var inter_col := CollisionShape3D.new()
	inter_col.name = "CollisionShape3D"
	inter_col.shape = inter_shape
	inter_col.position = Vector3(0.0, 1.0, 0.0)
	_add(inter, inter_col, root)

	# --- Điểm hồi sinh phía trước mặt trụ (+Z hướng về camera) ---
	var respawn_pt := Marker3D.new()
	respawn_pt.name = "RespawnPoint"
	respawn_pt.position = Vector3(0.0, 0.05, 1.55)
	_add(root, respawn_pt, root)

	# --- Nối @export giữa RestPoint và CheckpointPillarVisual ---
	root.set(&"interactable", inter)
	root.set(&"respawn_marker", respawn_pt)

	visuals.set(&"rest_point", root)
	visuals.set(&"capstone_node", cap_mi)
	visuals.set(&"crystal_node", cry_mi)
	visuals.set(&"crystal_light", light)
	visuals.set(&"sparkles_particles", sparkles)
	visuals.set(&"pulse_ring_mesh", ring)

	return root


static func _make_sparkles_node(tex_sparkle: Texture2D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "StarSparkles"
	p.position = Vector3(0.0, 1.38, 0.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 10
	p.lifetime = 1.65
	p.preprocess = 0.4

	var pm := ParticleProcessMaterial.new()
	pm.lifetime_randomness = 0.35
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	pm.emission_ring_height = 0.52
	pm.emission_ring_radius = 0.44
	pm.emission_ring_inner_radius = 0.26
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.12
	pm.initial_velocity_max = 0.28
	pm.gravity = Vector3(0.0, 0.05, 0.0)
	pm.scale_min = 0.65
	pm.scale_max = 1.20

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.95),
		Color(1.0, 1.0, 1.0, 0.80),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(0.35, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	p.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.95, 0.76, 1.0)
	mat.albedo_texture = tex_sparkle
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	quad.material = mat
	p.draw_pass_1 = quad
	return p


static func _make_pulse_ring_node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "PulseRing"
	mi.position = Vector3(0.0, 0.04, 0.0)
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var plane := PlaneMesh.new()
	plane.size = Vector2(1.8, 1.8)
	mi.mesh = plane

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.56, 0.74, 0.88, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.95),
		Color(1.0, 1.0, 1.0, 0.25),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var ring_tex := GradientTexture2D.new()
	ring_tex.width = 64
	ring_tex.height = 64
	ring_tex.fill = GradientTexture2D.FILL_RADIAL
	ring_tex.fill_from = Vector2(0.5, 0.5)
	ring_tex.fill_to = Vector2(1.0, 0.5)
	ring_tex.gradient = grad

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.26, 0.0)
	mat.albedo_texture = ring_tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


# ==============================================================================
# 5. TIỆN ÍCH LƯU RESOURCE
# ==============================================================================

static func _add(parent: Node, child: Node, owner_root: Node) -> void:
	parent.add_child(child)
	child.owner = owner_root


static func _save_mesh(mesh: ArrayMesh, path: String) -> ArrayMesh:
	var err := ResourceSaver.save(mesh, path)
	assert(err == OK, "Lưu mesh thất bại (%s): %d" % [path, err])
	mesh.take_over_path(path)
	var reloaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as ArrayMesh
	return reloaded if reloaded != null else mesh


static func _count_tris(mesh: ArrayMesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		total += verts.size() / 3
	return total
