@tool
extends EditorScript

## Dựng Scene cây gỗ mục gãy đổ v2 — không lá, dùng trực tiếp texture Bark_DeadTree (+ NormalMap):
##   - Phần GỐC CÂY (Stump — VĨNH VIỄN, không bị phá hủy):
##       + Gốc phình rãnh sâu, 7 rễ uốn cong bất đối xứng (có nhánh rễ rẽ) bám vào mô đất & đá vụn
##       + Miệng gãy vát xé lởm chởm lộ lõi gỗ khô bạc màu & hốc mục sẫm
##   - Phần THÂN CÂY GÃY ĐỔ (FallenTrunk — ĐỐT CHÁY BẰNG HỆ HỎA):
##       + Đầu gãy vát xé bất đối xứng khớp trực quan với vết gãy trên gốc cây
##       + Thân gỗ mục uốn cong tự nhiên, có u bướu/mắt gỗ, rãnh vỏ xoắn nhẹ & vết nứt dọc lộ gỗ khô
##       + Hệ cành khô phân nhánh nhiều tầng (cành chính cong khuỷu -> cành phụ -> nhánh nhỏ & mẩu cành gãy), không lá
##       + Chỉ phần thân đổ bị đốt cháy và lưu WorldState, phần gốc cây & va chạm gốc giữ nguyên vĩnh viễn!
##
## Cách chạy lại trong Godot Editor: mở file này trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/fallen_tree"
const SCENE_DIR := "res://scenes/objects/fallen_tree"
const SCENE_PATH := "res://scenes/objects/fallen_tree/fallen_dead_tree.tscn"

const TEX_BARK_ALBEDO := "res://assets/nature_pack/Bark_DeadTree.png"
const TEX_BARK_NORMAL := "res://assets/nature_pack/Bark_DeadTree_Normal.png"
const TEX_WOOD_PATH := "res://assets/meshes/fallen_tree/tex_fallen_heartwood.tres"
const TEX_SOIL_PATH := "res://assets/meshes/beehive/tex_hive_clay.png"
const TEX_DUST_PATH := "res://assets/sprites/dust/dust.png"

const OBSTACLE_SCRIPT := "res://scripts/objects/destructible_obstacle.gd"
const HEALTH_SCRIPT := "res://scripts/components/health_component.gd"
const HURT_SCRIPT := "res://scripts/area/obstacle_hurt_area_3d.gd"

const STUMP_CENTER := Vector3(-2.45, 0.0, 0.0)


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENE_DIR))

	# 1. Nạp texture Bark_DeadTree + NormalMap sẵn có của dự án và sinh texture lõi gỗ khô bạc màu
	var tex_bark := load(TEX_BARK_ALBEDO) as Texture2D
	var tex_bark_nrm := load(TEX_BARK_NORMAL) as Texture2D
	var tex_wood := _save_texture(_generate_weathered_wood_image(), TEX_WOOD_PATH)
	var tex_soil := load(TEX_SOIL_PATH) as Texture2D
	var tex_dust := load(TEX_DUST_PATH) as Texture2D

	assert(tex_bark != null, "Không load được Bark_DeadTree.png")

	var mat_bark := _make_bark_mat(tex_bark, tex_bark_nrm)
	var mat_wood := _make_simple_mat(tex_wood, Color(0.96, 0.90, 0.80))
	var mat_soil := _make_simple_mat(tex_soil, Color(0.82, 0.72, 0.62))

	# 2. Dựng bộ mesh cho Gốc cây (vĩnh viễn) và Thân cây đổ (không lá, phân nhánh khô chân thực)
	var stump_res := _build_stump_meshes(mat_bark, mat_wood)
	var stump_bark_mesh: ArrayMesh = _save_mesh(stump_res["bark"], MESH_DIR + "/fallen_tree_stump.tres")
	var stump_wood_mesh: ArrayMesh = _save_mesh(stump_res["wood"], MESH_DIR + "/fallen_tree_stump_wood.tres")
	var stump_soil_mesh: ArrayMesh = _save_mesh(_build_stump_soil_mesh(mat_soil), MESH_DIR + "/fallen_tree_stump_soil.tres")

	var trunk_res := _build_fallen_trunk_meshes(mat_bark, mat_wood)
	var trunk_bark_mesh: ArrayMesh = _save_mesh(trunk_res["bark"], MESH_DIR + "/fallen_tree_trunk.tres")
	var trunk_wood_mesh: ArrayMesh = _save_mesh(trunk_res["wood"], MESH_DIR + "/fallen_tree_trunk_wood.tres")

	# 3. Lắp ráp Scene hoàn chỉnh
	var root := Node3D.new()
	root.name = "FallenDeadTree"

	# --- Phần Gốc Cây (vĩnh viễn) ---
	var stump_node := Node3D.new()
	stump_node.name = "Stump"
	_add(root, stump_node, root)

	_add_mesh_node(stump_node, root, "StumpBark", stump_bark_mesh)
	_add_mesh_node(stump_node, root, "StumpHeartwood", stump_wood_mesh)
	_add_mesh_node(stump_node, root, "StumpSoil", stump_soil_mesh)

	var stump_body := StaticBody3D.new()
	stump_body.name = "StumpBlocker"
	stump_body.collision_layer = 1
	stump_body.collision_mask = 0
	_add(stump_node, stump_body, root)

	var stump_cyl := CylinderShape3D.new()
	stump_cyl.radius = 0.86
	stump_cyl.height = 1.65
	_add_collider(stump_body, root, "CollisionShape3D", stump_cyl, Vector3(STUMP_CENTER.x, 0.82, STUMP_CENTER.z))

	# --- Phần Thân Cây Đổ (bị đốt cháy bởi Hệ Hỏa, không lá) ---
	var trunk_node := Node3D.new()
	trunk_node.name = "FallenTrunk"
	_add(root, trunk_node, root)

	_add_mesh_node(trunk_node, root, "TrunkBark", trunk_bark_mesh)
	_add_mesh_node(trunk_node, root, "TrunkHeartwood", trunk_wood_mesh)

	# --- Collider chặn đường của phần thân đổ ---
	var trunk_body := StaticBody3D.new()
	trunk_body.name = "TrunkBlocker"
	trunk_body.collision_layer = 1
	trunk_body.collision_mask = 0
	_add(root, trunk_body, root)

	var trunk_box := BoxShape3D.new()
	trunk_box.size = Vector3(5.6, 1.85, 1.55)
	_add_collider(trunk_body, root, "CollisionShape3D", trunk_box, Vector3(1.15, 0.92, 0.0))

	# --- HealthComponent (chỉ tính cho thân cây đổ) ---
	var hp := Node3D.new()
	hp.name = "HealthComponent"
	var hp_script := load(HEALTH_SCRIPT)
	if hp_script != null:
		hp.set_script(hp_script)
		hp.set(&"max_health", 65.0)
	_add(root, hp, root)

	# --- HurtArea3D (chỉ bọc phần thân đổ, lọc Hệ Hỏa) ---
	var hurt := Area3D.new()
	hurt.name = "HurtArea3D"
	hurt.collision_layer = 16
	hurt.collision_mask = 0
	hurt.monitoring = false
	var hurt_script := load(HURT_SCRIPT)
	if hurt_script != null:
		hurt.set_script(hurt_script)
		hurt.set(&"element", 2)
		hurt.set(&"required_element", 4)
	_add(root, hurt, root)

	var hurt_box := BoxShape3D.new()
	hurt_box.size = Vector3(6.4, 2.25, 2.75)
	_add_collider(hurt, root, "CollisionShape3D", hurt_box, Vector3(1.25, 1.05, 0.0))

	# --- Hạt lửa & khói dọc thân đổ ---
	var burn_p := _make_fire_particles("BurnParticles", tex_dust, 18, 0.58, Vector3(2.5, 0.5, 0.65), 1.4, 3.2, 0.55, 1.15)
	burn_p.position = Vector3(1.1, 0.65, 0.0)
	_add(root, burn_p, root)

	var destroy_p := _make_fire_particles("DestroyParticles", tex_dust, 34, 0.80, Vector3(2.7, 0.6, 0.85), 2.0, 4.8, 0.85, 1.65)
	destroy_p.position = Vector3(1.2, 0.8, 0.0)
	_add(root, destroy_p, root)

	var obs_script := load(OBSTACLE_SCRIPT)
	if obs_script != null:
		root.set_script(obs_script)
		root.set(&"health", hp)
		root.set(&"hurt_area", hurt)
		root.set(&"blocker_body", trunk_body)
		root.set(&"visuals", trunk_node)
		root.set(&"burn_particles", burn_p)
		root.set(&"destroy_particles", destroy_p)
		root.set(&"persist_destroy", true)
		root.set(&"is_burnable", true)
		root.set(&"keep_root_on_destroy", true)
		root.set(&"reward_xp", 12)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	assert(err == OK, "pack() thất bại: %d" % err)
	var save_err := ResourceSaver.save(packed, SCENE_PATH)
	assert(save_err == OK, "Lưu scene thất bại: %d" % save_err)

	print("FallenDeadTree v2: dựng thành công %s (Stump AABB=%s, Trunk AABB=%s)" % [
		SCENE_PATH, stump_bark_mesh.get_aabb(), trunk_bark_mesh.get_aabb()
	])
	root.free()


# ==============================================================================
# 0. TEXTURE LÕI GỖ KHÔ BẠC MÀU (HÀI HÒA VỚI Bark_DeadTree.png)
# ==============================================================================

static func _generate_weathered_wood_image() -> Image:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Tông gỗ khô bạc màu ấm xám-nâu nhạt (không quá vàng chói) để ăn khớp với vỏ DeadTree
	var pal := [
		Color(0.32, 0.25, 0.20),
		Color(0.45, 0.36, 0.28),
		Color(0.56, 0.46, 0.35),
		Color(0.67, 0.56, 0.43),
		Color(0.76, 0.65, 0.51),
	]
	for y in sz:
		var fy := float(y) / float(sz)
		for x in sz:
			var fx := float(x) / float(sz)
			var fibers := 0.5 + 0.28 * sin(fx * TAU * 16.0 + 0.35 * sin(fy * TAU * 3.0)) + 0.14 * cos(fx * TAU * 31.0)
			var stain := (_hash(x / 8, y / 8, 61) - 0.5) * 0.24
			var fine := (_hash(x, y / 3, 29) - 0.5) * 0.14
			var val := clampf(0.54 + (fibers - 0.5) * 0.34 + stain + fine, 0.0, 1.0)
			var idx := clampi(int(round(val * float(pal.size() - 1))), 0, pal.size() - 1)
			img.set_pixel(x, y, pal[idx])
	return img


static func _hash(x: int, y: int, seed_val: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


# ==============================================================================
# 1. GỐC CÂY KHÔ XÙ XÌ + RỄ BẤT ĐỐI XỨNG + VẾT GÃY MỤC (Stump — VĨNH VIỄN)
# ==============================================================================

static func _build_stump_meshes(mat_bark: Material, mat_wood: Material) -> Dictionary:
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 22
	var stacks := 10
	var rings: Array = []

	for j in stacks + 1:
		var t := float(j) / float(stacks)
		var ring: Array[Vector3] = []
		for i in segs:
			var ang := float(i) / float(segs) * TAU
			var buttress := 1.0 \
				+ 0.28 * pow(1.0 - t, 1.7) * maxf(0.0, cos(5.0 * ang + 0.6)) \
				+ 0.15 * pow(1.0 - t, 1.3) * sin(3.0 * ang - 0.9) \
				+ 0.06 * cos(8.0 * ang + t * 2.0)
			var flare := 0.36 * exp(-t * 4.2)
			var r := (lerpf(0.74, 0.52, pow(t, 0.72)) + flare) * buttress

			# Miệng gãy bất đối xứng: lưng trái (-X) xé cao lởm chởm ~1.48m, mặt phải (+X) gãy sâu xuống ~0.58m
			var snap_dir := cos(ang)
			var jagged := 0.18 * sin(5.0 * ang + 0.9) + 0.13 * cos(9.0 * ang - 0.4) + 0.07 * sin(13.0 * ang)
			var top_h := 1.12 - 0.42 * snap_dir + jagged * (0.45 + 0.55 * (1.0 - snap_dir * 0.4))
			top_h = maxf(0.52, top_h)

			var y := lerpf(-0.22, top_h, t)
			var lean_x := 0.09 * t
			var lean_z := -0.04 * sin(t * PI)
			ring.append(STUMP_CENTER + Vector3(cos(ang) * r + lean_x, y, sin(ang) * r + lean_z))
		rings.append(ring)

	# Vỏ ngoài gốc cây (UV: u vòng quanh chu vi, v dọc theo chiều cao khớp sợi dọc Bark_DeadTree.png)
	for j in stacks:
		var t0 := float(j) / float(stacks)
		var t1 := float(j + 1) / float(stacks)
		for i in segs:
			var nxt := (i + 1) % segs
			var p00: Vector3 = rings[j][i]
			var p10: Vector3 = rings[j][nxt]
			var p11: Vector3 = rings[j + 1][nxt]
			var p01: Vector3 = rings[j + 1][i]

			var u0 := float(i) / float(segs) * 2.2
			var u1 := float(i + 1) / float(segs) * 2.2
			var v0 := t0 * 1.1
			var v1 := t1 * 1.1

			var s0 := lerpf(0.72, 1.00, t0)
			var s1 := lerpf(0.72, 1.00, t1)
			var c0 := Color(s0, s0 * 0.98, s0 * 0.96)
			var c1 := Color(s1, s1 * 0.98, s1 * 0.96)

			var mid := (p00 + p10 + p11 + p01) * 0.25
			var out_dir := Vector3(mid.x - STUMP_CENTER.x, 0.15, mid.z - STUMP_CENTER.z).normalized()
			_emit_tri_facing(st_bark, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), c0, c0, c1, out_dir)
			_emit_tri_facing(st_bark, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), c0, c1, c1, out_dir)

	# Lõi gỗ gãy & hốc mục tối bên trong miệng gốc
	var top_ring: Array = rings[stacks]
	var inner_ring: Array[Vector3] = []
	var hollow_center := STUMP_CENTER + Vector3(0.20, 0.56, 0.0)
	for i in segs:
		var p: Vector3 = top_ring[i]
		inner_ring.append(p.lerp(Vector3(STUMP_CENTER.x + 0.08, p.y - 0.10, STUMP_CENTER.z), 0.30))

	var c_wood_lip := Color(0.95, 0.90, 0.82)
	var c_wood_in := Color(0.72, 0.62, 0.50)
	var c_rot_core := Color(0.16, 0.12, 0.09)

	for i in segs:
		var nxt := (i + 1) % segs
		var u0 := float(i) / float(segs) * 2.2
		var u1 := float(i + 1) / float(segs) * 2.2
		_emit_tri_facing(st_wood, top_ring[i], top_ring[nxt], inner_ring[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.45), c_wood_lip, c_wood_lip, c_wood_in, Vector3.UP)
		_emit_tri_facing(st_wood, top_ring[i], inner_ring[nxt], inner_ring[i], Vector2(u0, 0.0), Vector2(u1, 0.45), Vector2(u0, 0.45), c_wood_lip, c_wood_in, c_wood_in, Vector3.UP)
		_emit_tri_facing(st_wood, hollow_center, inner_ring[i], inner_ring[nxt], Vector2(0.5, 1.0), Vector2(u0, 0.45), Vector2(u1, 0.45), c_rot_core, c_wood_in, c_wood_in, Vector3(0.25, 1.0, 0.0).normalized())

	# Các mảnh dăm gỗ gãy gọn gàng, tự nhiên quanh miệng xé
	var splinters := [
		{"ang": 2.95, "h": 0.44, "w": 0.14, "tilt": Vector3(0.10, 0.0, 0.04)},
		{"ang": 2.45, "h": 0.34, "w": 0.12, "tilt": Vector3(0.08, 0.0, -0.05)},
		{"ang": 3.55, "h": 0.38, "w": 0.13, "tilt": Vector3(0.06, 0.0, 0.08)},
		{"ang": 1.85, "h": 0.25, "w": 0.11, "tilt": Vector3(0.14, 0.0, 0.06)},
		{"ang": 4.30, "h": 0.28, "w": 0.11, "tilt": Vector3(0.12, 0.0, -0.06)},
	]
	for sp in splinters:
		var idx := int(round(fposmod(sp["ang"], TAU) / TAU * float(segs))) % segs
		var base_p: Vector3 = top_ring[idx].lerp(inner_ring[idx], 0.35)
		_emit_wood_splinter(st_wood, base_p, Vector3.UP + sp["tilt"], sp["h"], sp["w"])

	# 7 rễ uốn cong bất đối xứng (độ dày và chiều dài tự nhiên, có nhánh phụ) bám vào đất
	var root_paths := [
		{
			"pts": [
				STUMP_CENTER + Vector3(-0.42, 0.44, 0.32),
				STUMP_CENTER + Vector3(-0.88, 0.26, 0.62),
				STUMP_CENTER + Vector3(-1.32, 0.10, 0.72),
				STUMP_CENTER + Vector3(-1.75, -0.14, 0.96),
			],
			"rads": [0.25, 0.19, 0.12, 0.04],
		},
		{
			"pts": [
				STUMP_CENTER + Vector3(-0.50, 0.42, -0.10),
				STUMP_CENTER + Vector3(-1.02, 0.24, -0.04),
				STUMP_CENTER + Vector3(-1.52, 0.08, -0.22),
				STUMP_CENTER + Vector3(-1.95, -0.15, -0.18),
			],
			"rads": [0.27, 0.20, 0.13, 0.04],
		},
		{
			"pts": [
				STUMP_CENTER + Vector3(-0.34, 0.40, -0.42),
				STUMP_CENTER + Vector3(-0.72, 0.22, -0.82),
				STUMP_CENTER + Vector3(-1.12, 0.06, -1.16),
				STUMP_CENTER + Vector3(-1.42, -0.14, -1.42),
			],
			"rads": [0.22, 0.16, 0.10, 0.04],
		},
		{
			"pts": [
				STUMP_CENTER + Vector3(0.05, 0.42, 0.50),
				STUMP_CENTER + Vector3(0.12, 0.24, 0.96),
				STUMP_CENTER + Vector3(0.32, 0.08, 1.38),
				STUMP_CENTER + Vector3(0.45, -0.14, 1.66),
			],
			"rads": [0.24, 0.17, 0.11, 0.04],
		},
		{
			# Nhánh phụ tách ra từ rễ phía trước
			"pts": [
				STUMP_CENTER + Vector3(0.14, 0.20, 0.98),
				STUMP_CENTER + Vector3(-0.18, 0.07, 1.36),
				STUMP_CENTER + Vector3(-0.42, -0.12, 1.58),
			],
			"rads": [0.12, 0.08, 0.035],
		},
		{
			"pts": [
				STUMP_CENTER + Vector3(0.08, 0.38, -0.48),
				STUMP_CENTER + Vector3(0.28, 0.20, -0.92),
				STUMP_CENTER + Vector3(0.55, 0.06, -1.28),
				STUMP_CENTER + Vector3(0.72, -0.14, -1.52),
			],
			"rads": [0.22, 0.15, 0.10, 0.04],
		},
		{
			"pts": [
				STUMP_CENTER + Vector3(0.42, 0.32, 0.32),
				STUMP_CENTER + Vector3(0.86, 0.16, 0.62),
				STUMP_CENTER + Vector3(1.24, -0.12, 0.78),
			],
			"rads": [0.18, 0.12, 0.04],
		},
	]
	for rp in root_paths:
		_emit_organic_branch(st_bark, rp["pts"], rp["rads"], 7, 1.2, 0.74, 0.96, 1.5)

	st_bark.generate_normals()
	st_bark.generate_tangents()
	var bark_mesh := st_bark.commit()
	bark_mesh.surface_set_material(0, mat_bark)

	st_wood.generate_normals()
	var wood_mesh := st_wood.commit()
	wood_mesh.surface_set_material(0, mat_wood)

	return {"bark": bark_mesh, "wood": wood_mesh}


static func _build_stump_soil_mesh(mat_soil: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 16
	var rings := 4
	var grid: Array = []
	for j in rings + 1:
		var t := float(j) / float(rings)
		var ring: Array[Vector3] = []
		for i in segs:
			var ang := float(i) / float(segs) * TAU
			var wob := 0.86 + 0.16 * sin(3.0 * ang + 0.5) + 0.09 * cos(5.0 * ang - 1.1)
			var r := lerpf(0.28, 1.58, t) * wob
			var y := lerpf(0.22, -0.08, pow(t, 1.35)) + 0.03 * sin(4.0 * ang) * (1.0 - t)
			ring.append(STUMP_CENTER + Vector3(cos(ang) * r, y, sin(ang) * r))
		grid.append(ring)

	for j in rings:
		var t0 := float(j) / float(rings)
		var t1 := float(j + 1) / float(rings)
		for i in segs:
			var nxt := (i + 1) % segs
			var p00: Vector3 = grid[j][i]
			var p10: Vector3 = grid[j][nxt]
			var p11: Vector3 = grid[j + 1][nxt]
			var p01: Vector3 = grid[j + 1][i]
			var c0 := Color(0.84, 0.78, 0.72).lerp(Color(0.68, 0.62, 0.56), t0)
			var c1 := Color(0.84, 0.78, 0.72).lerp(Color(0.68, 0.62, 0.56), t1)
			_emit_tri_facing(st, p00, p10, p11, Vector2(p00.x * 0.6, p00.z * 0.6), Vector2(p10.x * 0.6, p10.z * 0.6), Vector2(p11.x * 0.6, p11.z * 0.6), c0, c0, c1, Vector3.UP)
			_emit_tri_facing(st, p00, p11, p01, Vector2(p00.x * 0.6, p00.z * 0.6), Vector2(p11.x * 0.6, p11.z * 0.6), Vector2(p01.x * 0.6, p01.z * 0.6), c0, c1, c1, Vector3.UP)

	var clods := [
		{"off": Vector3(-1.22, 0.08, 0.76), "s": Vector3(0.24, 0.14, 0.20), "seed": 1.1},
		{"off": Vector3(-0.76, 0.08, 1.12), "s": Vector3(0.21, 0.13, 0.18), "seed": 2.3},
		{"off": Vector3(0.42, 0.07, 1.02),  "s": Vector3(0.22, 0.14, 0.19), "seed": 3.5},
		{"off": Vector3(0.95, 0.05, 0.72),  "s": Vector3(0.16, 0.10, 0.14), "seed": 4.7},
		{"off": Vector3(-1.30, 0.07, -0.52),"s": Vector3(0.23, 0.14, 0.20), "seed": 5.9},
		{"off": Vector3(-0.54, 0.07, -1.14),"s": Vector3(0.22, 0.13, 0.19), "seed": 6.8},
		{"off": Vector3(0.50, 0.06, -0.92), "s": Vector3(0.19, 0.11, 0.17), "seed": 7.4},
		{"off": Vector3(1.52, 0.04, 0.42),  "s": Vector3(0.14, 0.08, 0.12), "seed": 8.2},
	]
	for cl in clods:
		_emit_rock_clod(st, STUMP_CENTER + cl["off"], cl["s"], cl["seed"])

	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_soil)
	return mesh


# ==============================================================================
# 2. THÂN CÂY KHÔ GÃY ĐỔ CHÂN THỰC + HỆ CÀNH KHÔ PHÂN NHÁNH (KHÔNG LÁ)
# ==============================================================================

static func _build_fallen_trunk_meshes(mat_bark: Material, mat_wood: Material) -> Dictionary:
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)

	# --- A. Thân chính uốn cong tự nhiên, có u mắt gỗ & đầu gãy vát xé khớp với gốc cây ---
	var spine := [
		Vector3(-1.82, 0.72,  0.00),  # 0: miệng gãy xé nối sát gốc
		Vector3(-1.35, 0.62,  0.04),  # 1
		Vector3(-0.80, 0.52,  0.10),  # 2
		Vector3(-0.22, 0.46,  0.12),  # 3: đoạn giữa tì nặng xuống đất
		Vector3( 0.36, 0.43,  0.06),  # 4: u mắt gỗ nhỏ
		Vector3( 0.92, 0.42, -0.04),  # 5
		Vector3( 1.48, 0.45, -0.10),  # 6: đoạn bắt đầu chia chạc tán
		Vector3( 2.02, 0.50, -0.04),  # 7: chạc phân nhánh chính
		Vector3( 2.52, 0.56,  0.06),  # 8
	]
	var rads := [0.54, 0.51, 0.47, 0.44, 0.45, 0.40, 0.37, 0.32, 0.25]
	var butt_ring := _emit_sculpted_trunk(st_bark, spine, rads, 18)

	# Đầu gãy vát xé lõi gỗ khô + dăm gỗ khớp đúng viền butt_ring
	_emit_torn_butt_from_ring(st_wood, butt_ring, Vector3(-1.82, 0.72, 0.0), Vector3(-1.0, 0.16, 0.0).normalized())

	# Một vết nứt bóc vỏ lộ lõi gỗ khô nhỏ trên lưng thân đổ (tăng độ chân thật gỗ mục)
	_emit_bark_scar_wood(st_wood, Vector3(0.05, 0.87, 0.10), Vector3(0.98, -0.05, -0.12).normalized(), 0.78, 0.14)

	# --- B. HỆ CÀNH KHÔ PHÂN NHÁNH NHIỀU TẦNG (cành chính -> cành phụ -> nhánh nhỏ, cong khuỷu tự nhiên) ---

	# 1) Cành gãy to vươn xéo lên trời từ mắt gỗ giữa thân
	var stub1 := [
		Vector3(0.28, 0.52, -0.04),
		Vector3(0.62, 0.78, -0.18),
		Vector3(1.02, 1.08, -0.28),
		Vector3(1.38, 1.32, -0.24),
	]
	_emit_organic_branch(st_bark, stub1, [0.22, 0.16, 0.11, 0.06], 9, 1.6, 0.78, 1.0, 1.1)
	_emit_wood_splinter(st_wood, stub1[3], (stub1[3] - stub1[2]).normalized(), 0.24, 0.055)
	# Nhánh con tách từ cành gãy 1
	_emit_organic_branch(st_bark, [
		Vector3(0.86, 0.96, -0.24),
		Vector3(1.18, 1.12, -0.58),
		Vector3(1.48, 1.18, -0.84),
	], [0.09, 0.055, 0.022], 6, 1.0, 0.80, 0.98, 2.4)

	# 2) Cành chống thấp phía trước (+Z) tì xuống mặt đất tạo thế đổ vững chãi
	var front_bough := [
		Vector3(0.75, 0.36, 0.18),
		Vector3(1.18, 0.28, 0.56),
		Vector3(1.66, 0.16, 0.92),
		Vector3(2.16, 0.08, 1.14),
		Vector3(2.58, 0.05, 1.36),
	]
	_emit_organic_branch(st_bark, front_bough, [0.20, 0.15, 0.11, 0.07, 0.03], 8, 2.0, 0.72, 0.96, 3.2)
	# Nhánh phụ từ cành chống trước
	_emit_organic_branch(st_bark, [
		Vector3(1.52, 0.20, 0.82),
		Vector3(1.88, 0.34, 1.24),
		Vector3(2.26, 0.42, 1.56),
		Vector3(2.56, 0.38, 1.78),
	], [0.095, 0.065, 0.04, 0.018], 6, 1.3, 0.76, 0.96, 4.1)

	# 3) Nhánh tán chính 1 — rẽ sang hướng sau-phải (-Z, +X, cong khuỷu lên)
	var bough_back := [
		Vector3(1.55, 0.50, -0.10),
		Vector3(2.05, 0.72, -0.46),
		Vector3(2.58, 1.04, -0.86),
		Vector3(3.16, 1.18, -1.16),
		Vector3(3.68, 1.12, -1.48),
		Vector3(4.06, 0.96, -1.66),
	]
	_emit_organic_branch(st_bark, bough_back, [0.26, 0.20, 0.15, 0.10, 0.06, 0.025], 10, 2.8, 0.78, 1.0, 5.3)
	# Cành phụ 3a
	_emit_organic_branch(st_bark, [
		Vector3(2.44, 0.96, -0.76),
		Vector3(2.84, 1.34, -0.62),
		Vector3(3.32, 1.62, -0.68),
		Vector3(3.72, 1.74, -0.58),
	], [0.12, 0.085, 0.05, 0.02], 7, 1.6, 0.82, 1.0, 6.2)
	# Nhánh nhỏ 3a-i
	_emit_organic_branch(st_bark, [
		Vector3(3.04, 1.46, -0.65),
		Vector3(3.36, 1.66, -0.98),
		Vector3(3.64, 1.72, -1.24),
	], [0.055, 0.032, 0.015], 5, 0.9, 0.84, 1.0, 7.1)
	# Cành phụ 3b (vươn sâu ra sau -Z)
	_emit_organic_branch(st_bark, [
		Vector3(2.88, 1.12, -1.02),
		Vector3(3.18, 0.92, -1.48),
		Vector3(3.48, 0.64, -1.86),
		Vector3(3.72, 0.44, -2.10),
	], [0.10, 0.07, 0.042, 0.018], 6, 1.4, 0.76, 0.96, 8.4)

	# 4) Nhánh tán chính 2 — tiếp nối thân vươn dài ra ngọn (+X, +Z)
	var bough_main := [
		Vector3(2.38, 0.54,  0.04),
		Vector3(2.96, 0.64,  0.26),
		Vector3(3.52, 0.62,  0.54),
		Vector3(4.06, 0.46,  0.78),
		Vector3(4.52, 0.28,  0.96),
	]
	_emit_organic_branch(st_bark, bough_main, [0.25, 0.19, 0.13, 0.08, 0.03], 10, 2.5, 0.76, 0.98, 9.2)
	# Cành phụ 4a (chĩa lên cao ở ngọn)
	_emit_organic_branch(st_bark, [
		Vector3(3.12, 0.65, 0.34),
		Vector3(3.58, 0.98, 0.22),
		Vector3(4.06, 1.24, 0.34),
		Vector3(4.46, 1.32, 0.24),
	], [0.13, 0.09, 0.052, 0.02], 7, 1.6, 0.82, 1.0, 10.5)
	# Nhánh nhỏ 4a-i
	_emit_organic_branch(st_bark, [
		Vector3(3.74, 1.08, 0.26),
		Vector3(4.02, 1.38, -0.06),
		Vector3(4.28, 1.54, -0.24),
	], [0.06, 0.036, 0.015], 5, 1.0, 0.84, 1.0, 11.2)
	# Cành phụ 4b (bò thấp về phía trước +Z)
	_emit_organic_branch(st_bark, [
		Vector3(3.56, 0.58, 0.56),
		Vector3(3.92, 0.42, 0.96),
		Vector3(4.24, 0.22, 1.32),
	], [0.09, 0.055, 0.022], 6, 1.2, 0.74, 0.94, 12.1)

	# 5) Nhánh tán chính 3 — vươn thẳng-lên (+X, nhẹ -Z) hoàn thiện khung tán cây chết
	var bough_top := [
		Vector3(2.42, 0.62, -0.04),
		Vector3(2.94, 0.96, -0.10),
		Vector3(3.48, 1.28,  0.02),
		Vector3(3.96, 1.48, -0.14),
		Vector3(4.36, 1.56, -0.26),
	]
	_emit_organic_branch(st_bark, bough_top, [0.18, 0.13, 0.088, 0.05, 0.02], 8, 2.1, 0.82, 1.0, 13.7)
	# Nhánh nhỏ 5a
	_emit_organic_branch(st_bark, [
		Vector3(3.26, 1.14, -0.04),
		Vector3(3.64, 1.44,  0.34),
		Vector3(3.96, 1.58,  0.58),
	], [0.072, 0.042, 0.016], 5, 1.1, 0.84, 1.0, 14.3)

	# 6) Mẩu cành phụ gãy ở mặt sau (-Z)
	var stub_back := [
		Vector3(-0.35, 0.48, -0.26),
		Vector3(-0.08, 0.42, -0.74),
		Vector3( 0.24, 0.28, -1.08),
	]
	_emit_organic_branch(st_bark, stub_back, [0.16, 0.10, 0.045], 7, 1.2, 0.74, 0.94, 15.1)
	_emit_wood_splinter(st_wood, stub_back[2], (stub_back[2] - stub_back[1]).normalized(), 0.16, 0.04)

	st_bark.generate_normals()
	st_bark.generate_tangents()
	var bark_mesh := st_bark.commit()
	bark_mesh.surface_set_material(0, mat_bark)

	st_wood.generate_normals()
	var wood_mesh := st_wood.commit()
	wood_mesh.surface_set_material(0, mat_wood)

	return {"bark": bark_mesh, "wood": wood_mesh}


# ==============================================================================
# CÁC HÀM ĐIÊU KHẮC THÂN & CÀNH TỰ NHIÊN
# ==============================================================================

## Dựng thân chính có độ xoắn thớ gỗ, u bướu tự nhiên, hơi ép bẹt mặt đáy khi tì đất
## và đầu gãy vát xé bất đối xứng (trả về vòng đỉnh đầu gãy để ghép lõi gỗ).
static func _emit_sculpted_trunk(st: SurfaceTool, pts: Array, radii: Array, sides: int) -> Array[Vector3]:
	var rings: Array = []
	var prev_up := Vector3.UP

	for i in pts.size():
		var p: Vector3 = pts[i]
		var r: float = radii[i]
		var t := float(i) / float(pts.size() - 1)
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()

		var right := tangent.cross(prev_up).normalized()
		var up := right.cross(tangent).normalized()
		prev_up = up

		var ring: Array[Vector3] = []
		for k in sides:
			var ang := float(k) / float(sides) * TAU
			# Rãnh vỏ xoắn nhẹ dọc thân + u mắt gỗ cục bộ
			var twist := ang + t * 1.15
			var flute := 1.0 \
				+ 0.085 * sin(twist * 5.0 + 0.4) \
				+ 0.055 * cos(twist * 8.0 - 0.9)
			# U bướu gỗ mục tại t ≈ 0.45 và t ≈ 0.72
			var burl1 := 0.14 * exp(-pow((t - 0.45) * 7.5, 2.0)) * maxf(0.0, cos(ang - 0.8))
			var burl2 := 0.11 * exp(-pow((t - 0.72) * 8.0, 2.0)) * maxf(0.0, cos(ang + 1.6))
			var local_r := r * (flute + burl1 + burl2)

			var ca := cos(ang)
			var sa := sin(ang)
			# Hơi ép bẹt phần bụng tì xuống đất ở đoạn giữa
			var bottom_flatten := 0.82 if (sa < -0.25 and t > 0.18 and t < 0.82) else 1.0
			var offset := (right * ca + up * (sa * bottom_flatten)) * local_r

			# Đầu gãy vát xé bất đối xứng ở i == 0 (mặt trên xé thụt, bụng/sườn lồi dăm)
			var tear_shift := 0.0
			if i == 0:
				tear_shift = 0.24 * sa + 0.14 * sin(ang * 4.0 + 0.7) + 0.08 * cos(ang * 7.0)
			elif i == 1:
				tear_shift = 0.08 * sa

			ring.append(p + offset + tangent * tear_shift)
		rings.append(ring)

	for i in pts.size() - 1:
		var t0 := float(i) / float(pts.size() - 1)
		var t1 := float(i + 1) / float(pts.size() - 1)
		var mid_axis: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for k in sides:
			var nxt := (k + 1) % sides
			var p00: Vector3 = rings[i][k]
			var p10: Vector3 = rings[i][nxt]
			var p11: Vector3 = rings[i + 1][nxt]
			var p01: Vector3 = rings[i + 1][k]

			# u quanh thân (~2.4 lần), v dọc chiều dài thân (~3.4 lần) -> khớp sợi dọc Bark_DeadTree.png!
			var u0 := float(k) / float(sides) * 2.4
			var u1 := float(k + 1) / float(sides) * 2.4
			var v0 := t0 * 3.4
			var v1 := t1 * 3.4

			var mid := (p00 + p10 + p11 + p01) * 0.25
			var out_dir := (mid - mid_axis).normalized()
			var up_lit := clampf(out_dir.y * 0.5 + 0.5, 0.0, 1.0)
			var s := lerpf(0.70, 1.02, up_lit)
			var col := Color(s, s * 0.98, s * 0.95)

			_emit_tri_facing(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), col, col, col, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), col, col, col, out_dir)

	var first_ring: Array[Vector3] = rings[0]
	return first_ring


static func _emit_organic_branch(st: SurfaceTool, pts: Array, radii: Array, sides: int,
		v_repeat: float, shade_bot: float, shade_top: float, seed_val: float) -> void:
	if pts.size() < 2:
		return
	var rings: Array = []
	var prev_up := Vector3.UP

	for i in pts.size():
		var p: Vector3 = pts[i]
		var r: float = radii[i]
		var t := float(i) / float(pts.size() - 1)
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()

		if absf(tangent.dot(prev_up)) > 0.92:
			prev_up = Vector3.RIGHT
		var right := tangent.cross(prev_up).normalized()
		var up := right.cross(tangent).normalized()
		prev_up = up

		# Nở nhẹ phần cổ cành (i == 0) để mọc liền mượt từ thân chính
		var collar := 1.24 if i == 0 else 1.0
		var ring: Array[Vector3] = []
		for k in sides:
			var ang := float(k) / float(sides) * TAU
			var wob := 1.0 + 0.09 * sin(ang * 3.0 + seed_val + t * 2.5) + 0.05 * cos(ang * 5.0 - seed_val)
			ring.append(p + (right * cos(ang) + up * sin(ang)) * (r * collar * wob))
		rings.append(ring)

	for i in pts.size() - 1:
		var t0 := float(i) / float(pts.size() - 1)
		var t1 := float(i + 1) / float(pts.size() - 1)
		var mid_axis: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for k in sides:
			var nxt := (k + 1) % sides
			var p00: Vector3 = rings[i][k]
			var p10: Vector3 = rings[i][nxt]
			var p11: Vector3 = rings[i + 1][nxt]
			var p01: Vector3 = rings[i + 1][k]

			var u0 := float(k) / float(sides) * 1.4
			var u1 := float(k + 1) / float(sides) * 1.4
			var v0 := t0 * v_repeat
			var v1 := t1 * v_repeat

			var mid := (p00 + p10 + p11 + p01) * 0.25
			var out_dir := (mid - mid_axis).normalized()
			var up_lit := clampf(out_dir.y * 0.5 + 0.5, 0.0, 1.0)
			var s := lerpf(shade_bot, shade_top, up_lit)
			var col := Color(s, s * 0.98, s * 0.96)

			_emit_tri_facing(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), col, col, col, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), col, col, col, out_dir)

	# Đóng kín đầu ngọn cành
	var tip_ring: Array = rings[pts.size() - 1]
	var last_p: Vector3 = pts[pts.size() - 1]
	var prev_p: Vector3 = pts[pts.size() - 2]
	var tip_dir: Vector3 = (last_p - prev_p).normalized()
	var tip_pt: Vector3 = last_p + tip_dir * (float(radii[pts.size() - 1]) * 1.6)
	var col_tip := Color(shade_top * 0.92, shade_top * 0.90, shade_top * 0.88)
	for k in sides:
		var nxt := (k + 1) % sides
		_emit_tri_facing(st, tip_ring[k], tip_ring[nxt], tip_pt, Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 1.0), col_tip, col_tip, col_tip, tip_dir)


static func _emit_torn_butt_from_ring(st_wood: SurfaceTool, outer_ring: Array[Vector3], center: Vector3, normal: Vector3) -> void:
	var n := normal.normalized()
	var segs := outer_ring.size()
	var core := center - n * 0.24
	var c_edge := Color(0.92, 0.86, 0.78)
	var c_core := Color(0.24, 0.18, 0.13)

	for i in segs:
		var nxt := (i + 1) % segs
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(nxt) / float(segs) * TAU
		_emit_tri_facing(st_wood, core, outer_ring[i], outer_ring[nxt],
			Vector2(0.5, 0.5), Vector2(0.5 + 0.45 * cos(a0), 0.5 + 0.45 * sin(a0)), Vector2(0.5 + 0.45 * cos(a1), 0.5 + 0.45 * sin(a1)),
			c_core, c_edge, c_edge, n)

	# 5 dăm gỗ xé tự nhiên bám dọc viền gãy
	for k in 5:
		var idx := (k * 3 + 1) % segs
		var p: Vector3 = outer_ring[idx].lerp(center, 0.22)
		var dir := (n + Vector3(0.0, 0.15 * sin(float(k) * 1.7), 0.12 * cos(float(k) * 2.1))).normalized()
		_emit_wood_splinter(st_wood, p, dir, 0.28 + 0.10 * sin(float(k) * 2.3), 0.095)


static func _emit_bark_scar_wood(st_wood: SurfaceTool, center: Vector3, dir: Vector3, length: float, half_w: float) -> void:
	var fwd := dir.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var p_start := center - fwd * (length * 0.5)
	var p_end := center + fwd * (length * 0.5)
	var p_l := center - right * half_w + up * 0.025
	var p_r := center + right * half_w + up * 0.025
	var p_mid := center + up * 0.04
	var c_hi := Color(0.90, 0.83, 0.72)
	var c_edge := Color(0.58, 0.49, 0.39)
	_emit_tri_facing(st_wood, p_start, p_l, p_mid, Vector2(0.0, 0.5), Vector2(0.5, 0.0), Vector2(0.5, 0.5), c_edge, c_edge, c_hi, up)
	_emit_tri_facing(st_wood, p_start, p_mid, p_r, Vector2(0.0, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 1.0), c_edge, c_hi, c_edge, up)
	_emit_tri_facing(st_wood, p_mid, p_l, p_end, Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(1.0, 0.5), c_hi, c_edge, c_edge, up)
	_emit_tri_facing(st_wood, p_mid, p_end, p_r, Vector2(0.5, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 1.0), c_hi, c_edge, c_edge, up)


static func _emit_wood_splinter(st: SurfaceTool, base_pos: Vector3, dir: Vector3, length: float, width: float) -> void:
	var d := dir.normalized()
	var ref := Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var right := d.cross(ref).normalized() * width
	var fwd := right.cross(d).normalized() * (width * 0.55)
	var tip := base_pos + d * length
	var b0 := base_pos - right - fwd
	var b1 := base_pos + right - fwd
	var b2 := base_pos + fwd * 1.4

	var c_base := Color(0.76, 0.66, 0.54)
	var c_tip := Color(0.94, 0.87, 0.76)
	_emit_tri_facing(st, b0, b1, tip, Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.25, 1.0), c_base, c_base, c_tip, -fwd)
	_emit_tri_facing(st, b1, b2, tip, Vector2(0.5, 0.0), Vector2(1.0, 0.0), Vector2(0.75, 1.0), c_base, c_base, c_tip, right + fwd)
	_emit_tri_facing(st, b2, b0, tip, Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.5, 1.0), c_base, c_base, c_tip, -right + fwd)


static func _emit_rock_clod(st: SurfaceTool, pos: Vector3, scale: Vector3, seed_val: float) -> void:
	var stacks := 3
	var slices := 6
	var rings: Array = []
	for j in stacks + 1:
		var phi := lerpf(0.2, PI - 0.2, float(j) / float(stacks))
		var ring: Array[Vector3] = []
		for i in slices:
			var theta := float(i) / float(slices) * TAU
			var d := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var facet := 0.85 + 0.18 * sin(theta * 2.0 + seed_val) + 0.10 * cos(phi * 3.0 - seed_val)
			var lp := Vector3(d.x * scale.x, d.y * scale.y, d.z * scale.z) * facet
			ring.append(pos + lp)
		rings.append(ring)

	var c_low := Color(0.66, 0.60, 0.54)
	var c_hi := Color(0.90, 0.84, 0.76)
	for j in stacks:
		var c0 := c_low.lerp(c_hi, 1.0 - float(j) / float(stacks))
		var c1 := c_low.lerp(c_hi, 1.0 - float(j + 1) / float(stacks))
		for i in slices:
			var nxt := (i + 1) % slices
			var p00: Vector3 = rings[j][i]
			var p10: Vector3 = rings[j][nxt]
			var p11: Vector3 = rings[j + 1][nxt]
			var p01: Vector3 = rings[j + 1][i]
			var out_dir := ((p00 + p10 + p11 + p01) * 0.25 - pos).normalized()
			_emit_tri_facing(st, p00, p10, p11, Vector2(0.1, 0.1), Vector2(0.6, 0.1), Vector2(0.6, 0.6), c0, c0, c1, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(0.1, 0.1), Vector2(0.6, 0.6), Vector2(0.1, 0.6), c0, c1, c1, out_dir)


static func _emit_tri_facing(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		ca: Color, cb: Color, cc: Color, desired_normal: Vector3) -> void:
	var cw_normal := (c - a).cross(b - a)
	if cw_normal.dot(desired_normal) >= 0.0:
		_emit_tri(st, a, b, c, uva, uvb, uvc, ca, cb, cc)
	else:
		_emit_tri(st, a, c, b, uva, uvc, uvb, ca, cc, cb)


static func _emit_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _make_bark_mat(albedo_tex: Texture2D, normal_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.06, 1.00, 0.95)
	mat.albedo_texture = albedo_tex
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.15
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	return mat


static func _make_simple_mat(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if tex != null:
		mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.92
	return mat


static func _make_fire_particles(node_name: String, dust_tex: Texture2D, amt: int, life: float,
		extents: Vector3, vmin: float, vmax: float, smin: float, smax: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.emitting = false
	p.amount = amt
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.78

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.80, 0.22, 1.0), Color(0.95, 0.34, 0.08, 0.9), Color(0.18, 0.14, 0.12, 0.0)])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 45.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = smin
	pm.scale_max = smax
	pm.color_ramp = grad_tex
	p.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.vertex_color_use_as_albedo = true
	if dust_tex != null:
		qmat.albedo_texture = dust_tex
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.particles_anim_h_frames = 5
	qmat.particles_anim_v_frames = 1
	qmat.particles_anim_loop = false
	qm.material = qmat
	p.draw_pass_1 = qm
	return p


static func _save_texture(img: Image, path: String) -> Texture2D:
	var tex := ImageTexture.create_from_image(img)
	var err := ResourceSaver.save(tex, path)
	assert(err == OK, "Không lưu được texture %s (err=%d)" % [path, err])
	tex.take_over_path(path)
	return load(path) as Texture2D


static func _save_mesh(mesh: ArrayMesh, path: String) -> ArrayMesh:
	var err := ResourceSaver.save(mesh, path)
	assert(err == OK, "Không lưu được mesh %s (err=%d)" % [path, err])
	mesh.take_over_path(path)
	return load(path) as ArrayMesh


static func _add(parent: Node, node: Node, owner_root: Node) -> void:
	parent.add_child(node)
	node.owner = owner_root


static func _add_mesh_node(parent: Node3D, owner_root: Node, node_name: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	_add(parent, mi, owner_root)
	return mi


static func _add_collider(parent: Node3D, owner_root: Node, node_name: String, shape: Shape3D, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = node_name
	cs.shape = shape
	cs.position = pos
	_add(parent, cs, owner_root)
	return cs
