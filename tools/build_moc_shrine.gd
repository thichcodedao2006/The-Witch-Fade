@tool
extends EditorScript

## Dựng bộ mesh & scene Đài tế đàn lộ thiên (Miếu thờ Mộc Hươu) cỡ bề thế (~9.1 m đường kính, vòm cao ~6 m, 3 mesh ~3.900 tris):
##   - res://assets/meshes/moc_shrine/moc_shrine_stone.tres        (1 surface: nền bát giác 2 cấp ~9.1 m, bậc thềm, 4 trụ lớn, cổng vòm ~6 m, bàn tế đàn)
##   - res://assets/meshes/moc_shrine/moc_shrine_roots.tres        (1 surface: rễ cổ thụ quấn trụ/vòm + vương miện gạc Mộc Hươu sải rộng ~3.8 m)
##   - res://assets/meshes/moc_shrine/moc_shrine_ritual_props.tres (3 surface gọn: Nước Thần, lễ vật quả/nấm/bình, vòng & ấn ký rune Mộc)
##   - res://scenes/objects/moc_shrine/moc_shrine.tscn             (tích hợp sẵn MocShrine 3 trạng thái, va chạm đi lên bậc được, Interactable + Markers)
##
## Tái sử dụng 100% texture có sẵn (0 KB ảnh mới):
##   - Đá nhám không bóng nhựa: T_RockTrim_BaseColor + T_Plaster_Normal + T_Plaster_ORM (khớp CheckpointPillar)
##   - Rễ cây & gạc Mộc:        Bark_TwistedTree + Bark_TwistedTree_Normal
##   - Hạt linh khí:            tex_checkpoint_sparkle.tres
##
## Chạy trong Godot Editor: mở file trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/moc_shrine"
const SCENE_DIR := "res://scenes/objects/moc_shrine"
const SCENE_PATH := "res://scenes/objects/moc_shrine/moc_shrine.tscn"

const TEX_STONE_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png"
const TEX_STONE_NORMAL := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_Normal.png"
const TEX_STONE_ORM := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_ORM.png"
const TEX_BARK_ALBEDO := "res://assets/nature_pack/Bark_TwistedTree.png"
const TEX_BARK_NORMAL := "res://assets/nature_pack/Bark_TwistedTree_Normal.png"
const TEX_SPARKLE_PATH := "res://assets/meshes/checkpoint/tex_checkpoint_sparkle.tres"

const SHRINE_SCRIPT := "res://scripts/objects/moc_shrine.gd"
const INTERACTABLE_SCRIPT := "res://scripts/area/interactable.gd"


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENE_DIR))

	var tex_stone := load(TEX_STONE_ALBEDO) as Texture2D
	var tex_stone_n := load(TEX_STONE_NORMAL) as Texture2D
	var tex_stone_orm := load(TEX_STONE_ORM) as Texture2D
	var tex_bark := load(TEX_BARK_ALBEDO) as Texture2D
	var tex_bark_n := load(TEX_BARK_NORMAL) as Texture2D
	var tex_sparkle := load(TEX_SPARKLE_PATH) as Texture2D

	assert(tex_stone != null, "Không load được T_RockTrim_BaseColor.png")
	assert(tex_stone_n != null, "Không load được T_Plaster_Normal.png")
	assert(tex_bark != null, "Không load được Bark_TwistedTree.png")

	var mat_stone := _make_stone_material(tex_stone, tex_stone_n, tex_stone_orm)
	var mat_roots := _make_root_material(tex_bark, tex_bark_n)
	var mat_water := _make_water_material()
	var mat_offerings := _make_offerings_material(tex_stone_n)
	var mat_runes := _make_rune_material()

	var stone_mesh := _build_stone_mesh(mat_stone)
	var roots_mesh := _build_roots_mesh(mat_roots)
	var props_mesh := _build_ritual_props_mesh(mat_water, mat_offerings, mat_runes)

	stone_mesh = _save_mesh(stone_mesh, MESH_DIR + "/moc_shrine_stone.tres")
	roots_mesh = _save_mesh(roots_mesh, MESH_DIR + "/moc_shrine_roots.tres")
	props_mesh = _save_mesh(props_mesh, MESH_DIR + "/moc_shrine_ritual_props.tres")

	var root := _assemble_scene(stone_mesh, roots_mesh, props_mesh, tex_sparkle)

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	assert(pack_err == OK, "pack() thất bại: %d" % pack_err)
	var save_err := ResourceSaver.save(packed, SCENE_PATH)
	assert(save_err == OK, "Lưu scene thất bại: %d" % save_err)

	var t_stone := _count_tris(stone_mesh)
	var t_roots := _count_tris(roots_mesh)
	var t_props := _count_tris(props_mesh)
	print("MocShrine: đã dựng %s | 3 meshes | tris: stone=%d, roots=%d, props=%d (tổng=%d) | stone AABB=%s" % [
		SCENE_PATH, t_stone, t_roots, t_props, t_stone + t_roots + t_props, stone_mesh.get_aabb()
	])
	root.free()


# ==============================================================================
# 1. VẬT LIỆU (TÁI SỬ DỤNG 100% TEXTURE CÓ SẴN, KHÔNG BÓNG NHỰA)
# ==============================================================================

static func _make_stone_material(albedo_tex: Texture2D, normal_tex: Texture2D, orm_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "MocShrine_AncientStone"
	mat.vertex_color_use_as_albedo = true
	# Tông đá vôi phong hóa sáng vừa khớp vách đá núi trong wood.tscn, nổi rõ rễ cây sẫm & gạc Mộc Hươu
	mat.albedo_color = Color(1.36, 1.35, 1.29, 1.0)
	mat.albedo_texture = albedo_tex
	mat.metallic = 0.0
	mat.metallic_specular = 0.06
	mat.roughness = 0.96
	if orm_tex != null:
		mat.roughness_texture = orm_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.ao_enabled = true
		mat.ao_texture = orm_tex
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.30
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = 1.25
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_root_material(albedo_tex: Texture2D, normal_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "MocShrine_AncientRoots"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.92, 0.86, 0.78, 1.0)
	mat.albedo_texture = albedo_tex
	mat.metallic = 0.0
	mat.metallic_specular = 0.08
	mat.roughness = 0.93
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_water_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "MocShrine_SacredWater"
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.28, 0.78, 0.66, 0.92)
	mat.metallic = 0.05
	mat.metallic_specular = 0.55
	mat.roughness = 0.16
	mat.emission_enabled = true
	mat.emission = Color(0.22, 0.92, 0.64, 1.0)
	mat.emission_energy_multiplier = 0.35
	return mat


static func _make_offerings_material(normal_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "MocShrine_Offerings"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.roughness = 0.84
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.35
	return mat


static func _make_rune_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "MocShrine_WoodRunes"
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.32, 0.96, 0.56, 0.0)
	mat.emission_enabled = true
	mat.emission = Color(0.36, 1.00, 0.58, 1.0)
	mat.emission_energy_multiplier = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


# ==============================================================================
# 2. MESH 1: TOÀN BỘ KIẾN TRÚC ĐÁ BỀ THẾ (~9.1 m ĐƯỜNG KÍNH, CỔNG VÒM CAO ~6 m)
# ==============================================================================

static func _build_stone_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var moss_bot := Color(0.46, 0.54, 0.44)      # rêu phong sẫm sát chân cỏ
	var stone_mid := Color(0.68, 0.70, 0.67)     # đá xám rêu trung tính
	var stone_top := Color(0.92, 0.91, 0.86)     # mặt đá phong hóa sáng ấm
	var stone_altar := Color(0.96, 0.95, 0.90)   # bàn tế đàn chạm khắc sáng nhẹ làm tâm điểm

	# --- A. Nền bát giác 2 cấp bề thế (đường kính ~9.1 m & ~7.0 m, tổng cao 0.50 m) ---
	_add_octagonal_slab(st, Vector3(0.0, 0.0, 0.0), 4.55, 4.38, 0.26, 0.05, 11.0,
		moss_bot, Color(0.80, 0.82, 0.76))
	_add_octagonal_slab(st, Vector3(0.0, 0.26, 0.0), 3.50, 3.36, 0.24, 0.045, 19.0,
		Color(0.56, 0.60, 0.54), Color(0.87, 0.87, 0.82))

	# --- B. Bậc thềm nghi lễ rộng mặt trước (+Z hướng về camera, 3 bậc bước êm lên y=0.50 m) ---
	_add_beveled_stone(st, Vector3(0.0, 0.085, 4.72), Vector3(3.05, 0.17, 0.68),
		0.040, 0.97, Vector3.ZERO, 0.015, 23.0, moss_bot, Color(0.84, 0.85, 0.80), 1.14)
	_add_beveled_stone(st, Vector3(0.0, 0.170, 4.18), Vector3(2.96, 0.34, 0.68),
		0.040, 0.97, Vector3.ZERO, 0.015, 29.0, moss_bot, Color(0.88, 0.88, 0.83), 1.15)
	_add_beveled_stone(st, Vector3(0.0, 0.245, 3.62), Vector3(2.86, 0.49, 0.72),
		0.038, 0.98, Vector3.ZERO, 0.013, 31.0, Color(0.54, 0.58, 0.52), stone_top, 1.15)

	# 2 bệ đá lớn hai bên đầu bậc thềm
	for sx in [-1.0, 1.0]:
		_add_beveled_stone(st, Vector3(sx * 1.82, 0.42, 4.30), Vector3(0.66, 0.84, 0.74),
			0.046, 0.92, Vector3(0.0, -sx * 0.08, sx * 0.02), 0.018, 37.0 + sx * 5.0,
			moss_bot, stone_top, 1.18)
		_add_beveled_stone(st, Vector3(sx * 1.82, 0.88, 4.30), Vector3(0.76, 0.16, 0.82),
			0.030, 0.96, Vector3(0.0, -sx * 0.08, sx * 0.02), 0.010, 43.0 + sx * 5.0,
			stone_mid, stone_altar, 1.18)

	# --- C. Cổng vòm đá cổ uy nghiêm phía sau (-Z, z = -3.08 m, đỉnh keystone cao ~6.0 m) ---
	var arch_z := -3.08
	for sx in [-1.0, 1.0]:
		var px: float = sx * 2.14
		var sd: float = 101.0 if sx < 0.0 else 131.0
		# Chân đế trụ cổng
		_add_beveled_stone(st, Vector3(px, 0.84, arch_z), Vector3(1.34, 0.74, 1.28),
			0.060, 0.94, Vector3(0.0, sx * 0.04, 0.0), 0.022, sd,
			moss_bot, Color(0.84, 0.84, 0.79), 1.16)
		# Thân trụ dưới
		_add_beveled_stone(st, Vector3(px, 1.98, arch_z), Vector3(1.04, 1.62, 1.02),
			0.056, 0.95, Vector3(0.0, -sx * 0.03, sx * 0.015), 0.022, sd + 7.0,
			Color(0.55, 0.59, 0.53), stone_top, 1.16)
		# Thân trụ trên
		_add_beveled_stone(st, Vector3(px * 0.99, 3.50, arch_z), Vector3(0.98, 1.50, 0.96),
			0.054, 0.95, Vector3(0.0, sx * 0.02, -sx * 0.01), 0.020, sd + 13.0,
			stone_mid, stone_top, 1.18)
		# Mũ đầu trụ (capital)
		_add_beveled_stone(st, Vector3(px * 0.98, 4.38, arch_z), Vector3(1.26, 0.34, 1.20),
			0.044, 1.04, Vector3.ZERO, 0.015, sd + 19.0,
			stone_mid, stone_altar, 1.20)

	# 5 phiến đá vòm cong khít theo cung tròn thực (keystone đỉnh ở y ≈ 5.86 m)
	var arch_blocks := [
		# [x, y, width, height, depth, roll_z, seed]
		[-1.88, 4.88, 1.12, 0.94, 0.98,  0.54, 161.0],
		[-1.04, 5.60, 1.16, 0.84, 0.94,  0.26, 167.0],
		[ 0.00, 5.86, 1.10, 0.98, 1.10,  0.00, 173.0],  # Keystone trung tâm nổi dày hơn
		[ 1.04, 5.60, 1.16, 0.84, 0.94, -0.26, 179.0],
		[ 1.88, 4.88, 1.12, 0.94, 0.98, -0.54, 185.0],
	]
	for ab in arch_blocks:
		var is_key: bool = absf(float(ab[0])) < 0.05
		_add_beveled_stone(st, Vector3(ab[0], ab[1], arch_z), Vector3(ab[2], ab[3], ab[4]),
			0.056, 0.96 if not is_key else 1.04, Vector3(0.0, 0.0, ab[5]), 0.016, ab[6],
			Color(0.62, 0.65, 0.60), stone_altar if is_key else stone_top, 1.20)

	# --- D. 4 Trụ đá đứng bề thế tạo vòng bán nguyệt (mở thoáng mặt trước +Z) ---
	var pillars := [
		# [pos_x, pos_z, h_bot, h_top, w, yaw, tilt_x, tilt_z, seed, has_broken_cap]
		[-3.62, -1.28, 1.62, 1.26, 0.84,  0.34,  0.02,  0.03, 211.0, true],
		[ 3.62, -1.28, 1.50, 0.90, 0.82, -0.30, -0.02, -0.04, 223.0, false],
		[-3.68,  1.54, 1.32, 0.72, 0.78,  0.52,  0.03, -0.02, 239.0, false],
		[ 3.68,  1.54, 1.54, 1.04, 0.82, -0.48, -0.02,  0.03, 251.0, true],
	]
	for pl in pillars:
		var px: float = pl[0]
		var pz: float = pl[1]
		var hb: float = pl[2]
		var ht: float = pl[3]
		var pw: float = pl[4]
		var yaw: float = pl[5]
		var tx: float = pl[6]
		var tz: float = pl[7]
		var sd: float = pl[8]
		var has_cap: bool = pl[9]
		# Bệ trụ
		_add_beveled_stone(st, Vector3(px, 0.44, pz), Vector3(pw * 1.28, 0.38, pw * 1.28),
			0.044, 0.94, Vector3(0.0, yaw, 0.0), 0.018, sd,
			moss_bot, stone_mid, 1.14)
		# Đoạn thân dưới
		_add_beveled_stone(st, Vector3(px, 0.60 + hb * 0.5, pz), Vector3(pw, hb, pw),
			0.052, 0.94, Vector3(tx, yaw, tz), 0.020, sd + 3.0,
			Color(0.54, 0.59, 0.52), stone_top, 1.16)
		# Đoạn thân trên
		_add_beveled_stone(st, Vector3(px + tz * 0.45, 0.60 + hb + ht * 0.46, pz - tx * 0.45),
			Vector3(pw * 0.88, ht, pw * 0.88),
			0.048, 0.86, Vector3(tx * 1.4, yaw + 0.06, tz * 1.8), 0.024, sd + 9.0,
			stone_mid, stone_top, 1.18)
		if has_cap:
			_add_beveled_stone(st, Vector3(px + tz * 0.65, 0.60 + hb + ht + 0.08, pz - tx * 0.65),
				Vector3(pw * 0.98, 0.22, pw * 0.98),
				0.032, 0.92, Vector3(tx * 1.6, yaw - 0.05, tz * 2.0), 0.015, sd + 15.0,
				stone_mid, stone_altar, 1.20)

	# --- E. Đá vỡ & đá cuội rêu phong quanh chân nền cho tự nhiên ---
	var rubbles := [
		[Vector3(-4.35, 0.18,  0.16), Vector3(0.76, 0.38, 0.58), Vector3(0.08,  0.42, -0.06), 271.0],
		[Vector3( 4.42, 0.16, -0.12), Vector3(0.68, 0.34, 0.54), Vector3(-0.05, -0.58, 0.09), 277.0],
		[Vector3( 3.12, 0.22, -3.40), Vector3(0.86, 0.44, 0.64), Vector3(0.10,  0.28,  0.14), 283.0],
		[Vector3(-3.22, 0.20, -3.32), Vector3(0.78, 0.40, 0.62), Vector3(-0.06, -0.35, -0.10), 293.0],
		[Vector3( 2.86, 0.15,  3.52), Vector3(0.58, 0.30, 0.50), Vector3(0.04,  0.75,  0.05), 307.0],
		[Vector3(-2.78, 0.16,  3.66), Vector3(0.64, 0.32, 0.48), Vector3(-0.04, -0.62, -0.05), 311.0],
	]
	for rb in rubbles:
		_add_beveled_stone(st, rb[0], rb[1], 0.042, 0.90, rb[2], 0.020, rb[3],
			moss_bot, Color(0.84, 0.85, 0.79), 1.15)

	# --- F. Bàn tế đàn đá ở chính giữa (rộng bề thế 2.36 × 1.46 m, cao vừa tầm nhân vật 2.08 m: mặt y = 1.48 m) ---
	var az := -0.36
	# Đế bệ bàn (y = 0.50 .. 0.76)
	_add_beveled_stone(st, Vector3(0.0, 0.63, az), Vector3(2.36, 0.26, 1.52),
		0.038, 0.95, Vector3.ZERO, 0.010, 331.0,
		Color(0.56, 0.60, 0.54), Color(0.88, 0.88, 0.83), 1.16)
	# Thân bàn tế đàn (y = 0.76 .. 1.34)
	_add_beveled_stone(st, Vector3(0.0, 1.05, az), Vector3(1.88, 0.60, 1.14),
		0.042, 0.97, Vector3.ZERO, 0.011, 337.0,
		Color(0.58, 0.61, 0.57), stone_top, 1.16)
	# 2 trụ ốp hai bên thân bàn
	for sx in [-1.0, 1.0]:
		_add_beveled_stone(st, Vector3(sx * 0.92, 1.04, az), Vector3(0.32, 0.62, 1.24),
			0.030, 0.96, Vector3.ZERO, 0.008, 347.0 + sx * 3.0,
			Color(0.60, 0.63, 0.58), stone_altar, 1.18)
	# Mặt bàn rộng (y = 1.32 .. 1.50 m)
	_add_beveled_stone(st, Vector3(0.0, 1.41, az), Vector3(2.40, 0.18, 1.48),
		0.034, 1.02, Vector3.ZERO, 0.008, 353.0,
		stone_mid, stone_altar, 1.20)
	# 4 thành gờ bao quanh lòng chậu Nước Thần ở giữa mặt bàn (lòng chậu 0.96 × 0.70 m, y = 1.50 .. 1.64 m)
	_add_beveled_stone(st, Vector3(0.0, 1.56, az + 0.41), Vector3(1.16, 0.15, 0.15),
		0.022, 0.94, Vector3.ZERO, 0.005, 359.0, stone_mid, stone_altar, 1.18)
	_add_beveled_stone(st, Vector3(0.0, 1.56, az - 0.41), Vector3(1.16, 0.15, 0.15),
		0.022, 0.94, Vector3.ZERO, 0.005, 367.0, stone_mid, stone_altar, 1.18)
	_add_beveled_stone(st, Vector3(-0.50, 1.56, az), Vector3(0.15, 0.15, 0.72),
		0.022, 0.94, Vector3.ZERO, 0.005, 373.0, stone_mid, stone_altar, 1.18)
	_add_beveled_stone(st, Vector3( 0.50, 1.56, az), Vector3(0.15, 0.15, 0.72),
		0.022, 0.94, Vector3.ZERO, 0.005, 379.0, stone_mid, stone_altar, 1.18)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


# ==============================================================================
# 3. MESH 2: RỄ CÂY CỔ QUẤN TRỤ & VƯƠNG MIỆN GẠC MỘC HƯƠU SẢI RỘNG ~3.8 m
# ==============================================================================

static func _build_roots_mesh(mat_roots: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var arch_z := -3.08
	var root_dark := Color(0.48, 0.42, 0.34)
	var root_moss := Color(0.56, 0.62, 0.44)
	var antler_base := Color(0.62, 0.52, 0.38)
	var antler_tip := Color(0.86, 0.80, 0.64)

	# --- A. Rễ cổ thụ bám sát chân trụ đá ôm xoắn lên vòm sau ---
	for sx in [-1.0, 1.0]:
		var sd: float = 11.0 if sx < 0.0 else 37.0
		# Rễ chính bám sát chân trụ cổng, quấn từ mặt ngoài sang mặt trước trụ lên tận mũ trụ
		var c1 := _sample_bezier_3(
			Vector3(sx * 2.86, 0.46, arch_z - 0.12),
			Vector3(sx * 2.72, 1.55, arch_z + 0.44),
			Vector3(sx * 2.14, 3.18, arch_z + 0.58),
			Vector3(sx * 2.24, 4.52, arch_z + 0.42),
			10, 0.045, sd
		)
		_emit_root_tube(st, c1, 0.20, 0.10, 6, root_dark, root_moss)

		# Nhánh rễ nối liền trực tiếp từ đỉnh c1 bò ôm qua mặt trước vai đá vòm lên khớp chân gạc
		var c2 := _sample_bezier_2(
			Vector3(sx * 2.24, 4.50, arch_z + 0.44),
			Vector3(sx * 1.44, 5.70, arch_z + 0.62),
			Vector3(sx * 0.40, 6.26, arch_z + 0.34),
			8, 0.03, sd + 5.0
		)
		_emit_root_tube(st, c2, 0.10, 0.060, 5, root_moss, antler_base)

		# Rễ bám đất bò từ rìa ngoài ôm vào thân trụ đá vòng ngoài (NW/NE)
		var c3 := _sample_bezier_2(
			Vector3(sx * 4.42, 0.04, -0.96),
			Vector3(sx * 3.98, 0.82, -1.12),
			Vector3(sx * 3.60, 1.98, -0.88),
			7, 0.04, sd + 13.0
		)
		_emit_root_tube(st, c3, 0.175, 0.060, 5, root_dark, root_moss)

		# Rễ mảnh ôm sát góc hông đế bàn tế đàn
		var c4 := _sample_bezier_2(
			Vector3(sx * 1.38, 0.49, -1.04),
			Vector3(sx * 1.18, 0.66, -0.44),
			Vector3(sx * 0.98, 1.08, -0.06),
			6, 0.022, sd + 21.0
		)
		_emit_root_tube(st, c4, 0.080, 0.032, 5, root_dark, root_moss)

	# --- B. Vương miện gạc Mộc Hươu trên đỉnh cổng vòm (y = 6.32 .. 7.85 m, sải ngang ~4.5 m) ---
	var crest_y := 6.34
	var crest_z := arch_z + 0.24

	# Vòng gỗ xoắn làm tâm huy hiệu ngay trên đỉnh keystone
	var ring_pts: Array[Vector3] = []
	var ring_segs := 10
	for i in range(ring_segs + 1):
		var a := float(i) / float(ring_segs) * TAU
		ring_pts.append(Vector3(cos(a) * 0.40, crest_y + 0.12 + sin(a) * 0.40, crest_z + sin(a * 2.0) * 0.04))
	_emit_root_tube(st, ring_pts, 0.088, 0.088, 5, antler_base, antler_base)

	# Cặp gạc hươu đối xứng 3 nhánh mỗi bên
	for sx in [-1.0, 1.0]:
		var main_beam := _sample_bezier_3(
			Vector3(sx * 0.28, crest_y - 0.02, crest_z),
			Vector3(sx * 0.96, crest_y + 0.08, crest_z + 0.14),
			Vector3(sx * 1.68, crest_y + 0.68, crest_z + 0.07),
			Vector3(sx * 1.98, crest_y + 1.50, crest_z - 0.05),
			8, 0.02, 71.0
		)
		_emit_root_tube(st, main_beam, 0.128, 0.034, 6, antler_base, antler_tip)

		var tine_1 := _sample_bezier_2(
			Vector3(sx * 0.80, crest_y + 0.12, crest_z + 0.10),
			Vector3(sx * 0.86, crest_y + 0.62, crest_z + 0.20),
			Vector3(sx * 0.72, crest_y + 1.12, crest_z + 0.16),
			5, 0.014, 77.0
		)
		_emit_root_tube(st, tine_1, 0.078, 0.025, 5, antler_base, antler_tip)

		var tine_2 := _sample_bezier_2(
			Vector3(sx * 1.34, crest_y + 0.40, crest_z + 0.10),
			Vector3(sx * 1.44, crest_y + 0.96, crest_z + 0.16),
			Vector3(sx * 1.34, crest_y + 1.48, crest_z + 0.10),
			5, 0.014, 83.0
		)
		_emit_root_tube(st, tine_2, 0.072, 0.022, 5, antler_base, antler_tip)

		var tine_3 := _sample_bezier_2(
			Vector3(sx * 1.74, crest_y + 0.88, crest_z + 0.04),
			Vector3(sx * 2.08, crest_y + 1.08, crest_z + 0.07),
			Vector3(sx * 2.32, crest_y + 1.36, crest_z + 0.03),
			4, 0.014, 89.0
		)
		_emit_root_tube(st, tine_3, 0.058, 0.020, 5, antler_base, antler_tip)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_roots)
	return mesh


# ==============================================================================
# 4. MESH 3: LỚP NGHI LỄ (SURFACE 0: NƯỚC THẦN, SURFACE 1: LỄ VẬT, SURFACE 2: RUNE MỘC)
# ==============================================================================

static func _build_ritual_props_mesh(
		mat_water: Material,
		mat_offerings: Material,
		mat_runes: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var az := -0.36

	# --- Surface 0: Mặt Nước Thần trong lòng chậu tế đàn ---
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wy := 1.585
	var water_c := Vector3(0.0, wy, az)
	var water_ring := [
		Vector3(-0.43, wy, az - 0.34),
		Vector3( 0.43, wy, az - 0.34),
		Vector3( 0.43, wy, az + 0.34),
		Vector3(-0.43, wy, az + 0.34),
	]
	var col_wc := Color(0.85, 1.00, 0.94)
	var col_we := Color(0.42, 0.84, 0.74)
	for i in 4:
		var j := (i + 1) % 4
		_emit_tri(st_w, water_c, water_ring[i], water_ring[j],
			Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			col_wc, col_we, col_we, Vector3.UP)
	st_w.generate_normals()
	st_w.commit(mesh)
	mesh.surface_set_material(0, mat_water)

	# --- Surface 1: Lễ vật đặt trên 2 bên mặt bàn tế đàn (y = 1.50 m) ---
	var st_o := SurfaceTool.new()
	st_o.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oy := 1.50

	# Trái: Đĩa gỗ/gốm + 3 Quả Mộc Chín tròn bầu
	_add_octagonal_slab(st_o, Vector3(-0.86, oy, az + 0.05), 0.28, 0.24, 0.048, 0.010, 401.0,
		Color(0.38, 0.24, 0.14), Color(0.54, 0.36, 0.22))
	_add_octa_fruit(st_o, Vector3(-0.93, oy + 0.105, az + 0.11), 0.082, Color(0.92, 0.56, 0.18), Color(0.68, 0.22, 0.12))
	_add_octa_fruit(st_o, Vector3(-0.78, oy + 0.100, az + 0.12), 0.076, Color(0.96, 0.68, 0.22), Color(0.74, 0.28, 0.14))
	_add_octa_fruit(st_o, Vector3(-0.86, oy + 0.115, az - 0.04), 0.086, Color(0.88, 0.44, 0.18), Color(0.60, 0.18, 0.10))

	# Phải: 2 cây Nấm Sương xanh ngọc + bình đựng Nước Thần
	_add_mushroom(st_o, Vector3(0.80, oy, az + 0.18), 0.048, 0.12, 0.130, Color(0.86, 0.90, 0.84), Color(0.42, 0.84, 0.78))
	_add_mushroom(st_o, Vector3(0.96, oy, az + 0.08), 0.038, 0.09, 0.102, Color(0.84, 0.88, 0.82), Color(0.36, 0.78, 0.74))
	_add_octagonal_slab(st_o, Vector3(0.86, oy, az - 0.22), 0.115, 0.140, 0.20, 0.018, 419.0,
		Color(0.40, 0.34, 0.28), Color(0.64, 0.56, 0.46))
	_add_octagonal_slab(st_o, Vector3(0.86, oy + 0.20, az - 0.22), 0.082, 0.096, 0.085, 0.012, 421.0,
		Color(0.52, 0.46, 0.38), Color(0.72, 0.64, 0.52))

	st_o.generate_normals()
	st_o.commit(mesh)
	mesh.surface_set_material(1, mat_offerings)

	# --- Surface 2: Vòng & dấu Rune hệ Mộc phát sáng (chỉ rực lên khi RITUAL_ACTIVE) ---
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rune_col := Color(0.52, 1.00, 0.68)
	var rune_core := Color(0.90, 1.00, 0.92)

	# 1. Vòng rune bát giác rộng trên mặt nền tầng 2 quanh tế đàn (y = 0.518 m)
	var r_in := 2.16
	var r_out := 2.40
	for i in 8:
		var a0 := (float(i) + 0.5) * TAU / 8.0
		var a1 := (float(i + 1) + 0.5) * TAU / 8.0
		var p0 := Vector3(cos(a0) * r_in, 0.518, sin(a0) * r_in)
		var p1 := Vector3(cos(a1) * r_in, 0.518, sin(a1) * r_in)
		var p2 := Vector3(cos(a1) * r_out, 0.518, sin(a1) * r_out)
		var p3 := Vector3(cos(a0) * r_out, 0.518, sin(a0) * r_out)
		_emit_quad(st_r, p0, p1, p2, p3,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1),
			rune_col, rune_col, rune_core, rune_core, Vector3.UP)

	# 2. Dấu thoi rune mặt trước thân tế đàn (+Z face)
	var fz := az + 0.595
	var fy := 1.05
	_emit_quad(st_r,
		Vector3(0.0, fy + 0.22, fz), Vector3(0.18, fy, fz),
		Vector3(0.0, fy - 0.22, fz), Vector3(-0.18, fy, fz),
		Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5),
		rune_core, rune_col, rune_core, rune_col, Vector3.BACK)
	for sx in [-1.0, 1.0]:
		_emit_quad(st_r,
			Vector3(sx * 0.44, fy + 0.13, fz), Vector3(sx * 0.54, fy, fz),
			Vector3(sx * 0.44, fy - 0.13, fz), Vector3(sx * 0.34, fy, fz),
			Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5),
			rune_core, rune_col, rune_core, rune_col, Vector3.BACK)

	# 3. Ấn ký sáng giữa vòng gạc Mộc Hươu trên đỉnh vòm
	var kz := -3.08 + 0.26
	var ky := 6.46
	_emit_quad(st_r,
		Vector3(0.0, ky + 0.26, kz), Vector3(0.20, ky, kz),
		Vector3(0.0, ky - 0.26, kz), Vector3(-0.20, ky, kz),
		Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5),
		rune_core, rune_col, rune_core, rune_col, Vector3.BACK)

	# 4. Ấn ký khắc trên mặt trước keystone (y = 5.86 m, đặt nhô hẳn 3 cm khỏi mặt vát)
	var kfz := -3.08 + 0.615
	_emit_quad(st_r,
		Vector3(0.0, 6.08, kfz), Vector3(0.16, 5.84, kfz),
		Vector3(0.0, 5.60, kfz), Vector3(-0.16, 5.84, kfz),
		Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5),
		rune_core, rune_col, rune_core, rune_col, Vector3.BACK)

	st_r.generate_normals()
	st_r.commit(mesh)
	mesh.surface_set_material(2, mat_runes)

	return mesh


# ==============================================================================
# 5. LẮP RÁP SCENE HOÀN CHỈNH (3 MESH + COLLISION + INTERACTABLE + MARKERS)
# ==============================================================================

static func _assemble_scene(
		stone_mesh: ArrayMesh,
		roots_mesh: ArrayMesh,
		props_mesh: ArrayMesh,
		tex_sparkle: Texture2D) -> Node3D:
	var root := Node3D.new()
	root.name = "MocShrine"
	var shrine_script := load(SHRINE_SCRIPT)
	assert(shrine_script != null, "Không load được moc_shrine.gd")
	root.set_script(shrine_script)

	# --- Nhóm hình ảnh (chỉ 3 MeshInstance3D!) ---
	var visuals := Node3D.new()
	visuals.name = "Visuals"
	_add(root, visuals, root)

	var stone_mi := MeshInstance3D.new()
	stone_mi.name = "StoneStructure"
	stone_mi.mesh = stone_mesh
	stone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(visuals, stone_mi, root)

	var roots_mi := MeshInstance3D.new()
	roots_mi.name = "AncientRoots"
	roots_mi.mesh = roots_mesh
	roots_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(visuals, roots_mi, root)

	var props_mi := MeshInstance3D.new()
	props_mi.name = "RitualProps"
	props_mi.mesh = props_mesh
	props_mi.visible = false
	props_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(visuals, props_mi, root)

	var light := OmniLight3D.new()
	light.name = "AltarLight"
	light.position = Vector3(0.0, 2.35, -0.25)
	light.light_color = Color(0.34, 0.96, 0.56)
	light.light_energy = 0.0
	light.omni_range = 10.5
	light.omni_attenuation = 1.45
	light.shadow_enabled = false
	light.visible = false
	_add(visuals, light, root)

	var particles := _make_spirit_particles(tex_sparkle)
	_add(visuals, particles, root)

	# --- Va chạm vật lý (Layer 1 = world): đi lên thềm mượt, chặn thân tế đàn & các trụ ---
	var body := StaticBody3D.new()
	body.name = "CollisionBody"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(root, body, root)

	_add_cyl_col(body, "FloorTier1", Vector3(0.0, 0.13, 0.0), 4.45, 0.26, root)
	_add_cyl_col(body, "FloorTier2", Vector3(0.0, 0.38, 0.0), 3.40, 0.24, root)
	var ramp_col := _add_box_col(body, "FrontStepRamp", Vector3(0.0, 0.17, 4.18), Vector3(2.96, 0.16, 1.95), root)
	ramp_col.rotation_degrees = Vector3(14.5, 0.0, 0.0)

	# Chặn bàn tế đàn ở giữa
	_add_box_col(body, "AltarCollider", Vector3(0.0, 1.06, -0.36), Vector3(2.42, 1.18, 1.50), root)
	# Chặn 2 trụ cổng vòm phía sau
	_add_box_col(body, "ArchPillarLeft", Vector3(-2.14, 2.6, -3.08), Vector3(1.32, 4.8, 1.26), root)
	_add_box_col(body, "ArchPillarRight", Vector3( 2.14, 2.6, -3.08), Vector3(1.32, 4.8, 1.26), root)
	# Chặn 4 trụ đứng vòng ngoài
	_add_cyl_col(body, "PillarNW", Vector3(-3.62, 1.65, -1.28), 0.58, 3.1, root)
	_add_cyl_col(body, "PillarNE", Vector3( 3.62, 1.55, -1.28), 0.56, 2.9, root)
	_add_cyl_col(body, "PillarSW", Vector3(-3.68, 1.35,  1.54), 0.54, 2.5, root)
	_add_cyl_col(body, "PillarSE", Vector3( 3.68, 1.50,  1.54), 0.56, 2.8, root)

	# --- Điểm hiển thị gợi ý & Vùng tương tác (Layer 7 = bit 64) ---
	var prompt_pt := Marker3D.new()
	prompt_pt.name = "PromptPoint"
	prompt_pt.position = Vector3(0.0, 2.55, -0.36)
	_add(root, prompt_pt, root)

	var inter := Area3D.new()
	inter.name = "Interactable"
	inter.position = Vector3(0.0, 0.50, -0.36)
	inter.collision_layer = 64
	inter.collision_mask = 0
	var inter_script := load(INTERACTABLE_SCRIPT)
	assert(inter_script != null, "Không load được interactable.gd")
	inter.set_script(inter_script)
	inter.set(&"prompt_text", "Cử hành nghi lễ")
	_add(root, inter, root)
	inter.set(&"prompt_marker", prompt_pt)
	_add_cyl_col(inter, "CollisionShape3D", Vector3(0.0, 1.0, 0.0), 2.75, 2.2, root)

	# --- Các Marker dựng sẵn cho cutscene nghi lễ MQ-MOC-07 ---
	var altar_center := Marker3D.new()
	altar_center.name = "AltarCenter"
	altar_center.position = Vector3(0.0, 1.58, -0.36)
	_add(root, altar_center, root)

	var keeper_pt := Marker3D.new()
	keeper_pt.name = "KeeperStandPoint"
	keeper_pt.position = Vector3(-1.55, 0.50, 1.45)
	_add(root, keeper_pt, root)

	var player_pt := Marker3D.new()
	player_pt.name = "PlayerStandPoint"
	player_pt.position = Vector3(1.35, 0.50, 1.85)
	_add(root, player_pt, root)

	# --- Nối @export ---
	root.set(&"ritual_props_mesh", props_mi)
	root.set(&"altar_light", light)
	root.set(&"spirit_particles", particles)
	root.set(&"interactable", inter)
	root.set(&"altar_center", altar_center)
	root.set(&"keeper_stand_point", keeper_pt)
	root.set(&"player_stand_point", player_pt)

	return root


static func _make_spirit_particles(tex_sparkle: Texture2D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "SpiritParticles"
	p.position = Vector3(0.0, 0.80, -0.36)
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 28
	p.lifetime = 2.6
	p.preprocess = 0.3

	var pm := ParticleProcessMaterial.new()
	pm.lifetime_randomness = 0.35
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	pm.emission_ring_height = 0.8
	pm.emission_ring_radius = 2.65
	pm.emission_ring_inner_radius = 0.70
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.05
	pm.gravity = Vector3(0.0, 0.14, 0.0)
	pm.scale_min = 0.85
	pm.scale_max = 1.60

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.20, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(0.65, 1.0, 0.78, 0.0),
		Color(0.55, 1.0, 0.72, 0.95),
		Color(0.32, 0.94, 0.56, 0.75),
		Color(0.24, 0.82, 0.48, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.72, 1.00, 0.82, 1.0)
	if tex_sparkle != null:
		mat.albedo_texture = tex_sparkle
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	quad.material = mat
	p.draw_pass_1 = quad
	return p


# ==============================================================================
# 6. TIỆN ÍCH HÌNH HỌC (KHỐI ĐÁ VÁT KÍN, BÁT GIÁC, ỐNG RỄ CÂY, QUẢ/NẤM)
# ==============================================================================

static func _add_octagonal_slab(
		st: SurfaceTool,
		base_center: Vector3,
		r_bot: float,
		r_top: float,
		height: float,
		bevel: float,
		seed_val: float,
		col_bot: Color,
		col_top: Color) -> void:
	var n := 8
	var y0 := base_center.y
	var y1 := base_center.y + height - bevel
	var y2 := base_center.y + height
	var r_inner := r_top - bevel

	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var ring2: Array[Vector3] = []
	for i in n:
		var ang := (float(i) + 0.5) * TAU / float(n)
		var ca := cos(ang)
		var sa := sin(ang)
		var j := _hash(float(i), seed_val, 1.7, 3.3) * 0.032
		ring0.append(Vector3(base_center.x + ca * (r_bot + j), y0, base_center.z + sa * (r_bot + j)))
		ring1.append(Vector3(base_center.x + ca * (r_top + j), y1, base_center.z + sa * (r_top + j)))
		ring2.append(Vector3(base_center.x + ca * (r_inner + j * 0.5), y2, base_center.z + sa * (r_inner + j * 0.5)))

	var uv_slab := func(u_f: float, v_f: float) -> Vector2:
		return Vector2(0.06 + clampf(u_f, 0.0, 1.0) * 0.36, 0.368 + clampf(v_f, 0.0, 1.0) * 0.110)

	var top_center := Vector3(base_center.x, y2, base_center.z)
	var edge_col := Color(minf(1.2, col_top.r * 1.12), minf(1.2, col_top.g * 1.12), minf(1.2, col_top.b * 1.10), 1.0)

	for i in n:
		var j := (i + 1) % n
		var out_dir := ((ring0[i] + ring0[j]) * 0.5 - Vector3(base_center.x, y0, base_center.z)).normalized()
		_emit_quad(st, ring0[i], ring0[j], ring1[j], ring1[i],
			uv_slab.call(0.0, 1.0), uv_slab.call(1.0, 1.0), uv_slab.call(1.0, 0.15), uv_slab.call(0.0, 0.15),
			col_bot, col_bot, col_top, col_top, out_dir)
		_emit_quad(st, ring1[i], ring1[j], ring2[j], ring2[i],
			uv_slab.call(0.0, 0.25), uv_slab.call(1.0, 0.25), uv_slab.call(1.0, 0.05), uv_slab.call(0.0, 0.05),
			edge_col, edge_col, edge_col, edge_col, (out_dir + Vector3.UP).normalized())
		_emit_tri(st, top_center, ring2[i], ring2[j],
			uv_slab.call(0.5, 0.5), uv_slab.call(0.0, 0.0), uv_slab.call(1.0, 0.0),
			col_top, col_top, col_top, Vector3.UP)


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

	var use_right_slab := _hash(seed_val, 1.0, 2.0, 3.0) > 0.0
	var u_min := 0.55 if use_right_slab else 0.05
	var u_span := 0.36
	var v_min := 0.365
	var v_span := 0.115
	var u_jitter := (_hash(seed_val, 5.0, 7.0, 11.0) * 0.5 + 0.5) * 0.04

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

	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var d := (basis * Vector3(float(ix), float(iy), float(iz))).normalized()
				var c: Color = vcol.call(iy, edge_boost * 1.03 if iy > 0 else 0.86)
				_emit_tri(st,
					verts[_vkey(ix, iy, iz, 0)], verts[_vkey(ix, iy, iz, 1)], verts[_vkey(ix, iy, iz, 2)],
					uv_box.call(0.45, 0.45), uv_box.call(0.55, 0.45), uv_box.call(0.50, 0.55),
					c, c, c, d)


static func _sample_bezier_2(p0: Vector3, p1: Vector3, p2: Vector3, steps: int, wobble: float, seed: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var p := omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2
		var env := sin(t * PI)
		p.x += sin(t * TAU * 1.3 + seed) * wobble * env
		p.y += cos(t * TAU * 1.1 + seed * 1.7) * wobble * 0.6 * env
		p.z += sin(t * TAU * 1.6 + seed * 2.1) * wobble * env
		pts.append(p)
	return pts


static func _sample_bezier_3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, steps: int, wobble: float, seed: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var p := (omt * omt * omt) * p0 + 3.0 * (omt * omt) * t * p1 + 3.0 * omt * (t * t) * p2 + (t * t * t) * p3
		var env := sin(t * PI)
		p.x += sin(t * TAU * 1.5 + seed) * wobble * env
		p.z += cos(t * TAU * 1.4 + seed * 1.9) * wobble * env
		pts.append(p)
	return pts


static func _emit_root_tube(
		st: SurfaceTool,
		pts: Array[Vector3],
		r0: float,
		r1: float,
		segs: int,
		col_start: Color,
		col_end: Color) -> void:
	if pts.size() < 2:
		return
	var rings: Array = []
	var lens: Array[float] = [0.0]
	var cum := 0.0
	for i in range(1, pts.size()):
		cum += pts[i].distance_to(pts[i - 1])
		lens.append(cum)

	var prev_right := Vector3.ZERO
	for i in range(pts.size()):
		var p := pts[i]
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - p).normalized()
		elif i == pts.size() - 1:
			tang = (p - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var right: Vector3
		if prev_right.length_squared() > 0.01 and absf(prev_right.dot(tang)) < 0.95:
			right = (prev_right - tang * prev_right.dot(tang)).normalized()
		else:
			var up_ref := Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT
			right = tang.cross(up_ref).normalized()
		prev_right = right
		var up := right.cross(tang).normalized()
		var t := float(i) / float(pts.size() - 1)
		var rad := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for s in segs:
			var ang := float(s) / float(segs) * TAU + t * 1.2
			ring.append(p + (right * cos(ang) + up * sin(ang)) * rad)
		rings.append(ring)

	for i in range(pts.size() - 1):
		var ra: Array = rings[i]
		var rb: Array = rings[i + 1]
		var ta := float(i) / float(pts.size() - 1)
		var tb := float(i + 1) / float(pts.size() - 1)
		var ca := col_start.lerp(col_end, ta)
		var cb := col_start.lerp(col_end, tb)
		var va: float = lens[i] * 0.55
		var vb: float = lens[i + 1] * 0.55
		for s in segs:
			var sn := (s + 1) % segs
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var p00: Vector3 = ra[s]
			var p10: Vector3 = ra[sn]
			var p01: Vector3 = rb[s]
			var p11: Vector3 = rb[sn]
			var out_d := ((p00 + p10 + p01 + p11) * 0.25 - (pts[i] + pts[i + 1]) * 0.5).normalized()
			_emit_quad(st, p00, p10, p11, p01,
				Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb),
				ca, ca, cb, cb, out_d)

	var tip_p := pts[pts.size() - 1]
	var last_r: Array = rings[rings.size() - 1]
	var end_dir := (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
	for s in segs:
		var sn := (s + 1) % segs
		_emit_tri(st, tip_p + end_dir * (r1 * 0.8), last_r[s], last_r[sn],
			Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0),
			col_end, col_end, col_end, end_dir)


static func _add_octa_fruit(st: SurfaceTool, center: Vector3, r: float, col_top: Color, col_bot: Color) -> void:
	var top := center + Vector3(0.0, r * 0.92, 0.0)
	var bot := center - Vector3(0.0, r * 0.78, 0.0)
	var r_hi: Array[Vector3] = []
	var r_lo: Array[Vector3] = []
	for i in 6:
		var a := float(i) * TAU / 6.0
		r_hi.append(center + Vector3(cos(a) * r * 0.86, r * 0.44, sin(a) * r * 0.86))
		r_lo.append(center + Vector3(cos(a) * r * 0.98, -r * 0.22, sin(a) * r * 0.98))
	var col_mid := col_top.lerp(col_bot, 0.42)
	for i in 6:
		var j := (i + 1) % 6
		var out_d := ((r_lo[i] + r_lo[j]) * 0.5 - center).normalized()
		_emit_tri(st, top, r_hi[i], r_hi[j], Vector2(0.5, 0), Vector2(0, 0.35), Vector2(1, 0.35),
			col_top, col_top, col_top, (out_d + Vector3.UP).normalized())
		_emit_quad(st, r_lo[i], r_lo[j], r_hi[j], r_hi[i],
			Vector2(0, 0.7), Vector2(1, 0.7), Vector2(1, 0.35), Vector2(0, 0.35),
			col_mid, col_mid, col_top, col_top, out_d)
		_emit_tri(st, bot, r_lo[i], r_lo[j], Vector2(0.5, 1), Vector2(0, 0.7), Vector2(1, 0.7),
			col_bot, col_mid, col_mid, (out_d + Vector3.DOWN).normalized())


static func _add_mushroom(st: SurfaceTool, base: Vector3, stem_r: float, stem_h: float, cap_r: float, stem_col: Color, cap_col: Color) -> void:
	_add_octagonal_slab(st, base, stem_r, stem_r * 0.82, stem_h, 0.006, 501.0, stem_col * 0.78, stem_col)
	var cap_y := base.y + stem_h - 0.012
	var apex := Vector3(base.x, cap_y + cap_r * 0.72, base.z)
	var under := Vector3(base.x, cap_y, base.z)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := float(i) * TAU / 6.0
		ring.append(Vector3(base.x + cos(a) * cap_r, cap_y, base.z + sin(a) * cap_r))
	for i in 6:
		var j := (i + 1) % 6
		var out_d := ((ring[i] + ring[j]) * 0.5 - under).normalized()
		_emit_tri(st, apex, ring[i], ring[j], Vector2(0.5, 0), Vector2(0, 1), Vector2(1, 1),
			cap_col.lightened(0.18), cap_col, cap_col, (out_d + Vector3.UP).normalized())
		_emit_tri(st, under, ring[i], ring[j], Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0),
			stem_col * 0.7, stem_col * 0.85, stem_col * 0.85, Vector3.DOWN)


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
		var tmp_p := b; b = c; c = tmp_p
		var tmp_u := ub; ub = uc; uc = tmp_u
		var tmp_c := cb; cb = cc; cc = tmp_c

	st.set_smooth_group(-1)
	st.set_color(ca); st.set_uv(ua); st.add_vertex(a)
	st.set_smooth_group(-1)
	st.set_color(cb); st.set_uv(ub); st.add_vertex(b)
	st.set_smooth_group(-1)
	st.set_color(cc); st.set_uv(uc); st.add_vertex(c)


static func _add_box_col(parent: Node, node_name: String, pos: Vector3, size: Vector3, owner_root: Node) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.name = node_name
	col.shape = shape
	col.position = pos
	_add(parent, col, owner_root)
	return col


static func _add_cyl_col(parent: Node, node_name: String, pos: Vector3, radius: float, height: float, owner_root: Node) -> CollisionShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var col := CollisionShape3D.new()
	col.name = node_name
	col.shape = shape
	col.position = pos
	_add(parent, col, owner_root)
	return col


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
