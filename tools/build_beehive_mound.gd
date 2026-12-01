@tool
extends EditorScript

## Dựng Scene tổ ong v3 — Ụ đất tổ ong khổng lồ (~38-42m ngang, cao ~20.5m) với cổng hang cỡ vừa cho Player:
##   - Dáng tháp đất tổ mối/ong đất nhiều chóp cao lớn (~2x kích thước v2), rãnh đứng & tầng đất nện rõ nét
##   - Cổng hang giữ kích thước vừa phải (~3.6m rộng × 3.2m cao) để Player (1.67m) bước vào tự nhiên
##   - Lộ rõ các mảng sáp ong lục giác (tex_hive_comb.png) ở vòm cổng hang và trong các khe nứt/hốc vỡ trên thân ụ
##   - Bộ texture pixel-art riêng (tex_hive_clay.png + tex_hive_comb.png, filter_nearest) tỉ lệ texel sắc nét
##   - 3 rễ cây cổ thụ to bám sát mặt đất ở chân ụ + đá cuội + thềm cửa hang bo tròn hòa nền
##   - Tích hợp sẵn Collision, SeeThroughZone (see_through_env.gdshader), AreaTransitionZone & ExitSpawnPoint
##
## Cách chạy lại trong Godot Editor: mở file này trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/beehive"
const SCENE_DIR := "res://scenes/objects/beehive"
const SCENE_PATH := "res://scenes/objects/beehive/beehive_mound.tscn"

const TEX_CLAY_PATH := "res://assets/meshes/beehive/tex_hive_clay.png"
const TEX_COMB_PATH := "res://assets/meshes/beehive/tex_hive_comb.png"

const SEE_THROUGH_SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"
const SEE_THROUGH_ZONE_SCRIPT := "res://scripts/area/see_through_zone.gd"
const TRANSITION_ZONE_SCRIPT := "res://scripts/area/area_transition_zone.gd"

const TEX_WOOD_BARK := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_BaseColor.png"
const TEX_ROCK := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png"

# --- Kích thước tổng thể của ụ đất (~2x bản trước, phủ hoành tráng vùng đất nâu) ---
const BASE_RX := 18.8           # Bán kính ngang X (~37.6m thân chính, ~42m cả chân loe)
const BASE_RZ := 17.5           # Bán kính dọc Z (~35m chiều sâu)
const PEAK_HEIGHT := 20.5       # Đỉnh tháp chính cao ~20.5m
const PEAK_OFFSET := Vector2(-0.9, -1.8)

const RADIAL_SEGS := 84
const RING_SEGS := 30

# --- Cổng hang giữ kích thước vừa phải cho Player (cao 1.67m) bước vào thoải mái ---
const ARCH_HALF_WIDTH := 1.82   # Rộng ~3.64m
const ARCH_HEIGHT := 3.25       # Cao ~3.25m
const ARCH_MOUTH_Z := 19.65     # Mặt ngoài cùng của vòm cổng hang (+Z)
const TUNNEL_BACK_Z := 12.60    # Đáy đường hầm ăn sâu ~7m vào trong thân ụ
const EXIT_SPAWN_Z := 21.10     # Điểm spawn người chơi khi từ trong tổ ong đi ra


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENE_DIR))

	# 1. Sinh bộ texture pixel-art riêng cho đất sét tổ ong & sáp lục giác nâu vàng sậm
	var tex_clay := _generate_clay_texture(TEX_CLAY_PATH)
	var tex_comb := _generate_honeycomb_texture(TEX_COMB_PATH)
	var shader := load(SEE_THROUGH_SHADER_PATH) as Shader
	var tex_wood := load(TEX_WOOD_BARK) as Texture2D
	var tex_rock := load(TEX_ROCK) as Texture2D

	assert(shader != null, "Không load được see_through_env.gdshader")
	assert(tex_clay != null and tex_comb != null, "Không sinh được texture đất sét / sáp ong")
	assert(tex_wood != null and tex_rock != null, "Không load được texture gỗ/đá")

	var mat_mound := _make_see_through_mat(shader, tex_clay, Color(1.04, 1.00, 0.96), true, Vector3(1.0, 1.0, 1.0))
	var mat_arch := _make_see_through_mat(shader, tex_clay, Color(0.95, 0.91, 0.86), true, Vector3(1.0, 1.0, 1.0))
	var mat_interior := _make_see_through_mat(shader, null, Color(1.0, 1.0, 1.0), true, Vector3(1.0, 1.0, 1.0))
	var mat_roots := _make_see_through_mat(shader, tex_wood, Color(1.05, 0.98, 0.90), true, Vector3(1.0, 1.0, 1.0))
	var mat_rocks := _make_see_through_mat(shader, tex_rock, Color(1.12, 1.02, 0.92), true, Vector3(1.0, 1.0, 1.0))
	var mat_comb := _make_see_through_mat(shader, tex_comb, Color(1.10, 1.02, 0.92), true, Vector3(1.0, 1.0, 1.0))

	# 2. Dựng các khối mesh thành phần
	var mound_result := _build_cathedral_mound_and_spires(mat_mound, mat_interior)
	var mound_mesh: ArrayMesh = mound_result["mound"]
	var spire_holes_mesh: ArrayMesh = mound_result["spire_holes"]

	var arch_vents_result := _build_arch_tunnel_and_clusters(mat_arch, mat_interior, mat_comb)
	var arch_vents_mesh: ArrayMesh = arch_vents_result["arch_vents"]
	var interior_mesh: ArrayMesh = _merge_interior_meshes(spire_holes_mesh, arch_vents_result["interior"], mat_interior)
	var comb_mesh: ArrayMesh = arch_vents_result["comb"]

	var roots_mesh := _build_ground_roots_mesh(mat_roots)
	var rocks_mesh := _build_rocks_and_threshold_mesh(mat_rocks)

	mound_mesh = _save_mesh(mound_mesh, MESH_DIR + "/beehive_mound_body.tres")
	arch_vents_mesh = _save_mesh(arch_vents_mesh, MESH_DIR + "/beehive_mound_arch_vents.tres")
	interior_mesh = _save_mesh(interior_mesh, MESH_DIR + "/beehive_mound_interior.tres")
	roots_mesh = _save_mesh(roots_mesh, MESH_DIR + "/beehive_mound_roots.tres")
	rocks_mesh = _save_mesh(rocks_mesh, MESH_DIR + "/beehive_mound_rocks.tres")
	comb_mesh = _save_mesh(comb_mesh, MESH_DIR + "/beehive_mound_wax.tres")

	# 3. Lắp ráp cây Scene hoàn chỉnh
	var root := Node3D.new()
	root.name = "BeehiveMound"

	var visuals := Node3D.new()
	visuals.name = "Visuals"
	_add(root, visuals, root)

	# Tất cả MeshInstance3D giữ local position = Vector3.ZERO để SeeThroughZone làm mờ đồng bộ
	_add_mesh_node(visuals, root, "MoundBody", mound_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(visuals, root, "CaveArchAndVents", arch_vents_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(visuals, root, "CaveInterior", interior_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh_node(visuals, root, "DryRoots", roots_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(visuals, root, "BaseRocks", rocks_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(visuals, root, "WaxAccents", comb_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	# Ánh vàng hổ phách trầm dịu hắt từ sâu bên trong cửa hang
	var glow_light := OmniLight3D.new()
	glow_light.name = "CaveGlowLight"
	glow_light.position = Vector3(0.0, 1.55, 16.0)
	glow_light.light_color = Color(0.98, 0.64, 0.20)
	glow_light.light_energy = 1.65
	glow_light.omni_range = 6.2
	glow_light.omni_attenuation = 1.65
	glow_light.shadow_enabled = false
	_add(visuals, glow_light, root)

	# 4. Collision thân ụ khổng lồ (Layer 1 = world), chừa hành lang vừa vặn đi thẳng vào cửa hang (+Z)
	var collisions := StaticBody3D.new()
	collisions.name = "Collisions"
	collisions.collision_layer = 1
	collisions.collision_mask = 0
	_add(root, collisions, root)

	# Khối lõi trung tâm & phần sau (z tối đa ~12.8 -> không chạm hành lang cổng hang z > 13.0)
	var core_cyl := CylinderShape3D.new()
	core_cyl.radius = 16.2
	core_cyl.height = 20.5
	_add_collider(collisions, root, "CoreCollider", core_cyl, Vector3(0.0, 10.25, -3.4))

	# Hai vai trái/phải ôm phần nửa trước của ụ (r = 9.4 tại x = ±11.2, z = 8.4 -> mở rộng ở giữa x ∈ [-1.8, +1.8])
	var shoulder_cyl := CylinderShape3D.new()
	shoulder_cyl.radius = 9.35
	shoulder_cyl.height = 14.0
	_add_collider(collisions, root, "LeftShoulderCollider", shoulder_cyl, Vector3(-11.2, 7.0, 8.4))
	_add_collider(collisions, root, "RightShoulderCollider", shoulder_cyl, Vector3(11.2, 7.0, 8.4))

	# Hai trụ đất sát hai bên miệng hang, chừa khe rộng 3.2m (x từ -1.6 đến +1.6)
	var jamb_box := BoxShape3D.new()
	jamb_box.size = Vector3(3.4, 5.2, 6.2)
	_add_collider(collisions, root, "LeftJambCollider", jamb_box, Vector3(-3.3, 2.6, 16.8))
	_add_collider(collisions, root, "RightJambCollider", jamb_box, Vector3(3.3, 2.6, 16.8))

	# Tường chặn đáy đường hầm phía sau vùng chuyển cảnh
	var back_wall := BoxShape3D.new()
	back_wall.size = Vector3(4.2, 4.2, 1.4)
	_add_collider(collisions, root, "TunnelBackCollider", back_wall, Vector3(0.0, 2.1, TUNNEL_BACK_Z + 0.7))

	# 5. Điểm tâm làm mờ + vùng SeeThroughZone phía sau ụ (-Z, mở rộng tương ứng chiều cao 20.5m)
	var fade_center := Marker3D.new()
	fade_center.name = "FadeCenter"
	fade_center.position = Vector3.ZERO
	_add(root, fade_center, root)

	var see_through_zone := Area3D.new()
	see_through_zone.name = "SeeThroughZone"
	see_through_zone.collision_layer = 0
	see_through_zone.collision_mask = 2
	see_through_zone.monitoring = true
	see_through_zone.monitorable = false
	see_through_zone.set_script(load(SEE_THROUGH_ZONE_SCRIPT))
	see_through_zone.set(&"fade_radius", 6.0)
	_add(root, see_through_zone, root)
	see_through_zone.set(&"fade_center", fade_center)

	var st_box := BoxShape3D.new()
	st_box.size = Vector3(40.0, 8.0, 32.0)
	_add_collider(see_through_zone, root, "CollisionShape3D", st_box, Vector3(0.0, 4.0, -28.0))

	# 6. Vùng kích hoạt chuyển cảnh ngay trong lòng cửa hang
	var entrance_zone := Area3D.new()
	entrance_zone.name = "EntranceTransition"
	entrance_zone.collision_layer = 0
	entrance_zone.collision_mask = 2
	entrance_zone.monitoring = true
	entrance_zone.monitorable = false
	entrance_zone.set_script(load(TRANSITION_ZONE_SCRIPT))
	entrance_zone.set(&"target_scene_path", "")
	entrance_zone.set(&"target_spawn_id", "FromExterior")
	entrance_zone.set(&"trigger_cooldown", 1.0)
	_add(root, entrance_zone, root)

	var portal_box := BoxShape3D.new()
	portal_box.size = Vector3(2.9, 3.1, 2.8)
	_add_collider(entrance_zone, root, "CollisionShape3D", portal_box, Vector3(0.0, 1.55, 15.6))

	# 7. Điểm spawn khi người chơi từ trong tổ ong đi ra
	var exit_spawn := Marker3D.new()
	exit_spawn.name = "ExitSpawnPoint"
	exit_spawn.position = Vector3(0.0, 0.1, EXIT_SPAWN_Z)
	_add(root, exit_spawn, root)

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	assert(pack_err == OK, "pack() thất bại: %d" % pack_err)
	var save_err := ResourceSaver.save(packed, SCENE_PATH)
	assert(save_err == OK, "Lưu scene thất bại: %d" % save_err)

	print("BeehiveMound v3: đã dựng thành công %s (AABB thân ụ: %s)" % [SCENE_PATH, mound_mesh.get_aabb()])
	root.free()


# ==============================================================================
# 0. SINH TEXTURE PIXEL-ART RIÊNG (ĐẤT SÉT PHÂN TẦNG & SÁP LỤC GIÁC TRẦM)
# ==============================================================================

static func _generate_clay_texture(save_path: String) -> Texture2D:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var palette := [
		Color(0.28, 0.19, 0.12),
		Color(0.38, 0.27, 0.17),
		Color(0.47, 0.33, 0.21),
		Color(0.54, 0.39, 0.25),
		Color(0.61, 0.45, 0.29),
		Color(0.68, 0.51, 0.34),
	]

	for y in sz:
		var fy := float(y) / float(sz)
		for x in sz:
			var fx := float(x) / float(sz)

			var flute := 0.5 \
				+ 0.22 * sin(fx * TAU * 4.0 + 0.45 * sin(fy * TAU * 2.0)) \
				+ 0.14 * cos(fx * TAU * 7.0 - 0.55 * sin(fy * TAU * 3.0))

			var wave_y := fy * TAU * 5.0 + 0.85 * sin(fx * TAU * 2.0) + 0.40 * cos(fx * TAU * 5.0)
			var strata := 0.5 + 0.5 * sin(wave_y)
			var ridge_edge := smoothstep(0.76, 0.96, strata) * 0.14 - smoothstep(0.20, 0.02, strata) * 0.16

			var blotch := (_pixel_hash(x / 8, y / 8, 71) - 0.5) * 0.22
			var h1 := _pixel_hash(x, y, 17)
			var h2 := _pixel_hash(x / 2, y / 2, 53)
			var val := 0.50 + (flute - 0.5) * 0.34 + ridge_edge + blotch + (h2 - 0.5) * 0.18 + (h1 - 0.5) * 0.11

			var pore := _pixel_hash(x / 3, y / 3, 97)
			if pore > 0.942 and (x % 3) < 2 and (y % 3) < 2:
				val -= 0.30

			var bayer := float(((x & 1) * 2 + (y & 1) * 3) % 4) / 4.0 - 0.5
			var idx := clampi(int(round(val * float(palette.size() - 1) + bayer * 0.45)), 0, palette.size() - 1)
			img.set_pixel(x, y, palette[idx])

	img.save_png(ProjectSettings.globalize_path(save_path))
	var tex := ImageTexture.create_from_image(img)
	tex.take_over_path(save_path)
	return load(save_path) if ResourceLoader.exists(save_path) else tex


## Sinh texture sáp ong lục giác nâu vàng sậm 128x128 seamless (ô lục giác to rõ 6x6 dễ đọc từ camera xa).
static func _generate_honeycomb_texture(save_path: String) -> Texture2D:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var cols := 6.0
	var rows := 6.0
	var cell_w := float(sz) / cols
	var cell_h := float(sz) / rows

	var c_deep := Color(0.13, 0.07, 0.02)      # Lõi lỗ tổ tối sâu
	var c_inner := Color(0.34, 0.20, 0.05)     # Thành trong lỗ
	var c_wax_dark := Color(0.56, 0.35, 0.10)  # Vách sáp sẫm
	var c_wax_mid := Color(0.76, 0.51, 0.15)   # Vách sáp nâu vàng sậm
	var c_wax_hi := Color(0.88, 0.64, 0.21)    # Mép sáp bắt sáng nhẹ

	for y in sz:
		for x in sz:
			var min_d := 999.0
			var best_dy := 0.0
			var best_id := 0
			var base_r := int(floor(float(y) / cell_h))
			var base_c := int(floor(float(x) / cell_w))

			for dr in range(-1, 2):
				var rr := base_r + dr
				var row_shift := 0.5 if ((rr & 1) != 0) else 0.0
				for dc in range(-1, 2):
					var cc := base_c + dc
					var cx := (float(cc) + row_shift + 0.5) * cell_w
					var cy := (float(rr) + 0.5) * cell_h
					var dx := absf(float(x) - cx) / (cell_w * 0.5)
					var dy := (float(y) - cy) / (cell_h * 0.5)
					var hex_d := maxf(dx, dx * 0.5 + absf(dy) * 0.866)
					if hex_d < min_d:
						min_d = hex_d
						best_dy = dy
						best_id = ((rr % 6) + 6) % 6 * 13 + ((cc % 6) + 6) % 6

			var n := (_pixel_hash(x, y, 31) - 0.5) * 0.07
			var cell_tint := (_pixel_hash(best_id, 7, 11) - 0.5) * 0.12
			var col: Color
			if min_d < 0.50 + n:
				col = c_deep if min_d < 0.36 else c_inner
			elif min_d < 0.72 + n:
				col = c_inner.lerp(c_wax_dark, clampf(0.5 + best_dy * 0.5 + cell_tint, 0.0, 1.0))
			else:
				var edge_lit := clampf(0.5 - best_dy * 0.45 + cell_tint + n, 0.0, 1.0)
				col = c_wax_dark.lerp(c_wax_mid, edge_lit)
				if min_d > 0.86 and best_dy < -0.10:
					col = c_wax_hi
			img.set_pixel(x, y, col)

	img.save_png(ProjectSettings.globalize_path(save_path))
	var tex := ImageTexture.create_from_image(img)
	tex.take_over_path(save_path)
	return load(save_path) if ResourceLoader.exists(save_path) else tex


static func _pixel_hash(x: int, y: int, seed_val: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


# ==============================================================================
# HÀM HÌNH HỌC THÁP ĐẤT TỔ MỐI / ONG ĐẤT PHÂN TẦNG (~38m × 20.5m)
# ==============================================================================

static func _mound_point(theta: float, t: float) -> Vector3:
	var rib_strength := sin(clampf(t, 0.0, 1.0) * PI * 0.92) * (1.0 - 0.32 * t)
	var flutes := 1.0 \
		+ 0.125 * cos(7.0 * theta + 0.35) * rib_strength \
		+ 0.075 * sin(4.0 * theta - 0.85) * (0.4 + 0.6 * rib_strength) \
		+ 0.055 * cos(11.0 * theta + 1.40) * rib_strength \
		+ 0.032 * sin(3.0 * theta + 0.95)

	var front_align := maxf(0.0, sin(theta))
	var front_shoulder := pow(front_align, 2.0) * (1.0 - pow(front_align, 6.0)) * 0.12 * (1.0 - t)
	flutes += front_shoulder

	var r_profile: float
	if t <= 0.0:
		r_profile = 1.13
	else:
		var skirt := 0.19 * exp(-t * 6.5)
		var tower := pow(maxf(0.0, 1.0 - t), 0.78) * 0.84 + 0.14 * (1.0 - t * 0.86)
		var ring_wave := sin(t * TAU * 5.0 - 0.7)
		var strata := 0.042 * (ring_wave + 0.32 * sin(t * TAU * 10.0)) * smoothstep(0.06, 0.18, t) * (1.0 - t * 0.55)
		r_profile = maxf(0.11, tower + skirt + strata)

	var twist_noise := 1.0 + 0.03 * sin(5.0 * theta + t * 5.2) * rib_strength

	var rx := BASE_RX * flutes * r_profile * twist_noise
	var rz := BASE_RZ * flutes * r_profile * twist_noise

	var drift := smoothstep(0.08, 0.96, t)
	var cx := PEAK_OFFSET.x * drift
	var cz := PEAK_OFFSET.y * drift

	var x := cx + cos(theta) * rx
	var z := cz + sin(theta) * rz

	var y: float
	if t <= 0.0:
		y = -0.45
	else:
		var y_base := pow(t, 0.96) * PEAK_HEIGHT
		var crest_undul := (0.60 * cos(3.0 * theta + 0.9) + 0.36 * sin(7.0 * theta - 0.4)) * smoothstep(0.2, 1.0, t)
		var step_ledge := 0.24 * cos(t * TAU * 5.0) * smoothstep(0.08, 0.25, t) * (1.0 - t * 0.5)
		y = maxf(0.0, y_base + crest_undul + step_ledge)

	return Vector3(x, y, z)


static func _is_inside_arch_cutout(p: Vector3) -> bool:
	if p.z < 11.0:
		return false
	if absf(p.x) >= ARCH_HALF_WIDTH:
		return false
	var nx := p.x / ARCH_HALF_WIDTH
	var arch_y := ARCH_HEIGHT * sqrt(maxf(0.0, 1.0 - nx * nx * 0.90))
	return p.y < arch_y


static func _mound_surface_with_normal(theta: float, t: float) -> Dictionary:
	var p := _mound_point(theta, t)
	var eps_th := 0.035
	var eps_t := 0.018
	var p_th := _mound_point(theta + eps_th, t)
	var p_t := _mound_point(theta, minf(0.98, t + eps_t))
	var tangent_th := (p_th - p).normalized()
	var tangent_t := (p_t - p).normalized()
	var n := tangent_t.cross(tangent_th).normalized()
	if n.dot(Vector3(p.x, p.y * 0.4, p.z)) < 0.0:
		n = -n
	return {"pos": p, "normal": n}


# ==============================================================================
# 1. THÁP CHÍNH + 7 ỐNG KHÓI / CHÓP ĐẤT PHỤ LIỀN KHỐI (MoundBody)
# ==============================================================================

static func _build_cathedral_mound_and_spires(mat_mound: Material, mat_interior: Material) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_holes := SurfaceTool.new()
	st_holes.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array = []
	for j in RING_SEGS + 1:
		var t := float(j) / float(RING_SEGS)
		var ring: Array[Vector3] = []
		for i in RADIAL_SEGS:
			var theta := float(i) / float(RADIAL_SEGS) * TAU
			ring.append(_mound_point(theta, t))
		grid.append(ring)

	for j in RING_SEGS:
		var t0 := float(j) / float(RING_SEGS)
		var t1 := float(j + 1) / float(RING_SEGS)
		for i in RADIAL_SEGS:
			var i_next := (i + 1) % RADIAL_SEGS
			var p00: Vector3 = grid[j][i]
			var p10: Vector3 = grid[j][i_next]
			var p11: Vector3 = grid[j + 1][i_next]
			var p01: Vector3 = grid[j + 1][i]

			var center := (p00 + p10 + p11 + p01) * 0.25
			if _is_inside_arch_cutout(center):
				continue

			var q00 := _clamp_out_of_arch(p00)
			var q10 := _clamp_out_of_arch(p10)
			var q11 := _clamp_out_of_arch(p11)
			var q01 := _clamp_out_of_arch(p01)

			# Tăng tỉ lệ lặp UV tương ứng kích thước ~2x để texel pixel-art vẫn sắc nét
			var u0 := float(i) / float(RADIAL_SEGS) * 26.0
			var u1 := float(i + 1) / float(RADIAL_SEGS) * 26.0
			var v0 := t0 * 9.5
			var v1 := t1 * 9.5

			var c00 := _mound_vertex_color(q00, t0, float(i) / float(RADIAL_SEGS) * TAU)
			var c10 := _mound_vertex_color(q10, t0, float(i_next) / float(RADIAL_SEGS) * TAU)
			var c11 := _mound_vertex_color(q11, t1, float(i_next) / float(RADIAL_SEGS) * TAU)
			var c01 := _mound_vertex_color(q01, t1, float(i) / float(RADIAL_SEGS) * TAU)

			_emit_quad_outward(st, q00, q10, q11, q01,
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1),
				c00, c10, c11, c01)

	# Miệng ống khói lớn trên đỉnh tháp chính
	var top_ring: Array = grid[RING_SEGS]
	_emit_chimney_cap(st, st_holes, top_ring, Vector3(PEAK_OFFSET.x, PEAK_HEIGHT, PEAK_OFFSET.y), 2.4)

	# 7 ống khói / chóp đất phụ cỡ lớn hợp nhất liền khối quanh tháp chính
	var spires := [
		{"base": Vector3(-11.0, -0.45, 7.2),  "r_bot": 6.4, "r_top": 1.35, "h": 12.8, "lean": Vector2(1.4, -1.0), "seed": 1.3, "open": true},
		{"base": Vector3(11.2, -0.45, 6.2),   "r_bot": 6.6, "r_top": 1.45, "h": 14.0, "lean": Vector2(-1.5, -0.8), "seed": 2.7, "open": true},
		{"base": Vector3(-11.8, -0.45, -6.4), "r_bot": 7.2, "r_top": 1.55, "h": 15.8, "lean": Vector2(1.9, 1.0),  "seed": 4.1, "open": true},
		{"base": Vector3(11.4, -0.45, -7.8),  "r_bot": 6.8, "r_top": 1.30, "h": 14.4, "lean": Vector2(-1.7, 1.1), "seed": 5.5, "open": true},
		{"base": Vector3(-14.6, -0.45, 0.4),  "r_bot": 5.4, "r_top": 1.10, "h": 9.0,  "lean": Vector2(1.0, 0.0),  "seed": 6.9, "open": true},
		{"base": Vector3(15.0, -0.45, -0.6),  "r_bot": 5.6, "r_top": 1.15, "h": 9.6,  "lean": Vector2(-1.1, 0.2), "seed": 8.2, "open": true},
		{"base": Vector3(-1.2, -0.45, -13.2), "r_bot": 7.4, "r_top": 1.60, "h": 15.2, "lean": Vector2(0.2, 1.7),  "seed": 9.4, "open": true},
	]
	for sp in spires:
		_emit_fluted_spire(st, st_holes, sp["base"], sp["r_bot"], sp["r_top"], sp["h"], sp["lean"], sp["seed"], sp["open"])

	# Thềm đất nện bo tròn mềm mại dẫn vào cửa hang (+Z)
	_emit_threshold_apron(st)

	st.generate_normals()
	var mound_mesh := st.commit()
	mound_mesh.surface_set_material(0, mat_mound)

	st_holes.generate_normals()
	var holes_mesh := st_holes.commit()
	holes_mesh.surface_set_material(0, mat_interior)

	return {"mound": mound_mesh, "spire_holes": holes_mesh}


static func _emit_fluted_spire(st: SurfaceTool, st_holes: SurfaceTool,
		base_pos: Vector3, r_bot: float, r_top: float, height: float,
		lean: Vector2, seed_val: float, open_top: bool) -> void:
	var segs := 20
	var stacks := 13
	var rings: Array = []

	for j in stacks + 1:
		var t := float(j) / float(stacks)
		var ring: Array[Vector3] = []
		var r_base := lerpf(r_bot, r_top, pow(t, 0.72))
		var flare := 0.22 * r_bot * exp(-t * 6.0)
		var strata := 0.08 * r_base * sin(t * TAU * 3.5 + seed_val) * (1.0 - t * 0.5)
		var cx := base_pos.x + lean.x * smoothstep(0.0, 1.0, t)
		var cz := base_pos.z + lean.y * smoothstep(0.0, 1.0, t)
		var y := base_pos.y + t * (height - base_pos.y)

		for i in segs:
			var ang := float(i) / float(segs) * TAU
			var flute := 1.0 \
				+ 0.14 * cos(5.0 * ang + seed_val) * (1.0 - t * 0.45) \
				+ 0.08 * sin(3.0 * ang - seed_val * 1.4)
			var r := (r_base + flare + strata) * flute
			var dy := 0.26 * sin(3.0 * ang + seed_val) * t
			ring.append(Vector3(cx + cos(ang) * r, y + dy, cz + sin(ang) * r))
		rings.append(ring)

	for j in stacks:
		var t0 := float(j) / float(stacks)
		var t1 := float(j + 1) / float(stacks)
		var axis_c := Vector3(base_pos.x + lean.x * t0, base_pos.y + t0 * height, base_pos.z + lean.y * t0)
		for i in segs:
			var nxt := (i + 1) % segs
			var p00: Vector3 = rings[j][i]
			var p10: Vector3 = rings[j][nxt]
			var p11: Vector3 = rings[j + 1][nxt]
			var p01: Vector3 = rings[j + 1][i]

			var ang0 := float(i) / float(segs) * TAU
			var ang1 := float(nxt) / float(segs) * TAU
			var f0 := 0.90 + 0.10 * cos(5.0 * ang0 + seed_val)
			var f1 := 0.90 + 0.10 * cos(5.0 * ang1 + seed_val)
			var shade0 := lerpf(0.76, 1.00, t0) * f0
			var shade1 := lerpf(0.76, 1.00, t1) * f1
			var c00 := Color(shade0, shade0 * 0.96, shade0 * 0.91)
			var c10 := Color(lerpf(0.76, 1.00, t0) * f1, lerpf(0.76, 1.00, t0) * f1 * 0.96, lerpf(0.76, 1.00, t0) * f1 * 0.91)
			var c11 := Color(shade1, shade1 * 0.96, shade1 * 0.91)
			var c01 := Color(lerpf(0.76, 1.00, t1) * f0, lerpf(0.76, 1.00, t1) * f0 * 0.96, lerpf(0.76, 1.00, t1) * f0 * 0.91)

			var u0 := float(i) / float(segs) * 7.0
			var u1 := float(i + 1) / float(segs) * 7.0
			var v0 := t0 * 5.8
			var v1 := t1 * 5.8

			var mid := (p00 + p10 + p11 + p01) * 0.25
			var out_dir := Vector3(mid.x - axis_c.x, 0.18, mid.z - axis_c.z).normalized()
			_emit_tri_facing(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), c00, c10, c11, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), c00, c11, c01, out_dir)

	var top_center := Vector3(base_pos.x + lean.x, height, base_pos.z + lean.y)
	if open_top:
		_emit_chimney_cap(st, st_holes, rings[stacks], top_center, 1.65)


static func _emit_chimney_cap(st_rim: SurfaceTool, st_hole: SurfaceTool, outer_ring: Array, center: Vector3, depth: float) -> void:
	var segs := outer_ring.size()
	var inner_lip: Array[Vector3] = []
	var deep_ring: Array[Vector3] = []
	for i in segs:
		var p: Vector3 = outer_ring[i]
		inner_lip.append(p.lerp(center, 0.34) + Vector3(0.0, 0.12, 0.0))
		deep_ring.append(p.lerp(center, 0.52) - Vector3(0.0, depth, 0.0))

	var c_out := Color(0.98, 0.94, 0.88)
	var c_in := Color(0.62, 0.54, 0.45)
	var c_wall := Color(0.10, 0.07, 0.05)
	var c_core := Color(0.03, 0.02, 0.015)
	var floor_center := center - Vector3(0.0, depth + 0.35, 0.0)

	for i in segs:
		var nxt := (i + 1) % segs
		var u0 := float(i) / float(segs) * 4.0
		var u1 := float(i + 1) / float(segs) * 4.0
		_emit_tri_facing(st_rim, outer_ring[i], outer_ring[nxt], inner_lip[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.5), c_out, c_out, c_in, Vector3.UP)
		_emit_tri_facing(st_rim, outer_ring[i], inner_lip[nxt], inner_lip[i], Vector2(u0, 0.0), Vector2(u1, 0.5), Vector2(u0, 0.5), c_out, c_in, c_in, Vector3.UP)

		var in_dir := (center - (inner_lip[i] + inner_lip[nxt]) * 0.5)
		in_dir.y = 0.0
		in_dir = in_dir.normalized()
		_emit_tri_facing(st_hole, inner_lip[i], inner_lip[nxt], deep_ring[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), c_wall, c_wall, c_core, in_dir)
		_emit_tri_facing(st_hole, inner_lip[i], deep_ring[nxt], deep_ring[i], Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), c_wall, c_core, c_core, in_dir)
		_emit_tri_facing(st_hole, floor_center, deep_ring[i], deep_ring[nxt], Vector2(0.5, 0.5), Vector2.ZERO, Vector2.RIGHT, c_core, c_core, c_core, Vector3.UP)


static func _clamp_out_of_arch(p: Vector3) -> Vector3:
	if p.z < 11.0 or not _is_inside_arch_cutout(p):
		return p
	var nx := p.x / ARCH_HALF_WIDTH
	var ny := p.y / ARCH_HEIGHT
	var mag := sqrt(nx * nx + ny * ny)
	if mag < 0.001:
		return Vector3(0.0, ARCH_HEIGHT, p.z)
	var scale := 1.03 / mag
	return Vector3(nx * scale * ARCH_HALF_WIDTH, maxf(0.0, ny * scale * ARCH_HEIGHT), p.z)


static func _mound_vertex_color(p: Vector3, t: float, theta: float) -> Color:
	var base_col := Color(0.76, 0.70, 0.64)
	var mid_col := Color(0.93, 0.89, 0.84)
	var top_col := Color(1.00, 0.96, 0.91)

	var col: Color
	if t < 0.25:
		col = base_col.lerp(mid_col, smoothstep(0.0, 0.25, t))
	else:
		col = mid_col.lerp(top_col, smoothstep(0.25, 1.0, t))

	var flute_ao := 0.88 + 0.12 * cos(7.0 * theta + 0.35)
	var strata_ao := 0.93 + 0.07 * sin(t * TAU * 5.0 - 0.5)

	var arch_dist := Vector2(p.x, p.y - 1.5).length()
	var arch_ao := 1.0
	if p.z > 13.0 and arch_dist < 5.0:
		arch_ao = lerpf(0.78, 1.0, smoothstep(2.0, 5.0, arch_dist))

	var m := flute_ao * strata_ao * arch_ao
	return Color(col.r * m, col.g * m, col.b * m, 1.0)


## Thềm đất nện dẫn vào cổng hang: trong hang phẳng rộng, mép trước bo cong bầu dục chìm dần xuống nền (không còn góc vuông thô).
static func _emit_threshold_apron(st: SurfaceTool) -> void:
	var cols := 10
	var rows := 6
	var z_vals := [TUNNEL_BACK_Z - 0.4, 14.5, 16.8, 18.6, 20.1, 21.1, 21.8]
	var half_widths := [2.45, 2.50, 2.60, 2.85, 3.00, 2.65, 1.75]
	var center_heights := [0.02, 0.03, 0.04, 0.05, 0.03, 0.00, -0.09]

	var pts: Array = []
	for r in rows + 1:
		var row_pts: Array[Vector3] = []
		var z_base: float = z_vals[r]
		var hw: float = half_widths[r]
		var cy: float = center_heights[r]
		for c in cols + 1:
			var u := float(c) / float(cols) * 2.0 - 1.0
			var x := u * hw
			# Bo tròn 2 hàng mép ngoài theo đường cong tự nhiên
			var curve_back := 0.0
			if r >= rows - 1:
				curve_back = -0.65 * (u * u) * float(r - (rows - 2)) * 0.55
			var edge_drop := -0.10 * pow(absf(u), 2.8)
			row_pts.append(Vector3(x, cy + edge_drop, z_base + curve_back))
		pts.append(row_pts)

	for r in rows:
		for c in cols:
			var p00: Vector3 = pts[r][c]
			var p10: Vector3 = pts[r][c + 1]
			var p11: Vector3 = pts[r + 1][c + 1]
			var p01: Vector3 = pts[r + 1][c]

			var shade0 := lerpf(0.22, 0.90, smoothstep(TUNNEL_BACK_Z, 19.8, p00.z))
			var shade1 := lerpf(0.22, 0.90, smoothstep(TUNNEL_BACK_Z, 19.8, p01.z))
			var col0 := Color(shade0, shade0 * 0.95, shade0 * 0.90)
			var col1 := Color(shade1, shade1 * 0.95, shade1 * 0.90)

			var uv00 := Vector2(p00.x * 0.45, p00.z * 0.45)
			var uv10 := Vector2(p10.x * 0.45, p10.z * 0.45)
			var uv11 := Vector2(p11.x * 0.45, p11.z * 0.45)
			var uv01 := Vector2(p01.x * 0.45, p01.z * 0.45)

			_emit_tri_facing(st, p00, p10, p11, uv00, uv10, uv11, col0, col0, col1, Vector3.UP)
			_emit_tri_facing(st, p00, p11, p01, uv00, uv11, uv01, col0, col1, col1, Vector3.UP)


# ==============================================================================
# 2. CỔNG HANG CỠ VỪA + MẢNG SÁP ONG LỘ RÕ (tex_hive_comb) + CỤM HỐC TỔ
# ==============================================================================

static func _build_arch_tunnel_and_clusters(mat_arch: Material, mat_interior: Material, mat_comb: Material) -> Dictionary:
	var st_arch := SurfaceTool.new()
	st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_int := SurfaceTool.new()
	st_int.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_comb := SurfaceTool.new()
	st_comb.begin(Mesh.PRIMITIVE_TRIANGLES)

	# --- A. Cổng hang cỡ vừa (rộng ~3.6m, cao ~3.25m) ăn sâu vào mặt trước ụ lớn (z = 19.65 -> 12.60) ---
	var arch_segs := 22
	var tunnel_slices := [
		{"z": ARCH_MOUTH_Z, "w": 2.02, "h": 3.42, "thick": 1.15, "c_out": Color(0.92, 0.87, 0.81), "c_in": Color(0.76, 0.70, 0.63)},
		{"z": 18.85,        "w": 1.84, "h": 3.22, "thick": 1.70, "c_out": Color(0.96, 0.91, 0.85), "c_in": Color(0.62, 0.55, 0.48)},
		{"z": 17.50,        "w": 1.70, "h": 3.04, "thick": 2.25, "c_out": Color(0.88, 0.83, 0.77), "c_in": Color(0.42, 0.36, 0.30)},
		{"z": 15.80,        "w": 1.58, "h": 2.86, "thick": 1.60, "c_out": Color(0.76, 0.71, 0.65), "c_in": Color(0.18, 0.14, 0.10)},
		{"z": 14.15,        "w": 1.46, "h": 2.66, "thick": 0.80, "c_out": Color(0.56, 0.50, 0.44), "c_in": Color(0.08, 0.06, 0.04)},
		{"z": TUNNEL_BACK_Z,"w": 1.38, "h": 2.48, "thick": 0.45, "c_out": Color(0.32, 0.27, 0.22), "c_in": Color(0.04, 0.03, 0.02)},
	]

	var inner_rings: Array = []
	var outer_rings: Array = []

	for s_idx in tunnel_slices.size():
		var sl: Dictionary = tunnel_slices[s_idx]
		var z: float = sl["z"]
		var w: float = sl["w"]
		var h: float = sl["h"]
		var thick: float = sl["thick"]
		var in_ring: Array[Vector3] = []
		var out_ring: Array[Vector3] = []

		for k in arch_segs + 1:
			var frac := float(k) / float(arch_segs)
			var ang := PI * (1.0 - frac)
			var jitter := 1.0 + 0.045 * sin(frac * TAU * 4.0 + float(s_idx) * 1.2)
			var ix := cos(ang) * w * jitter
			var iy := sin(ang) * h * jitter + 0.22 * pow(sin(ang), 2.5)
			if k == 0 or k == arch_segs:
				iy = -0.30
			in_ring.append(Vector3(ix, iy, z))

			var hood_rib := 1.0 + 0.12 * cos(frac * TAU * 3.0) + 0.22 * pow(sin(ang), 2.0)
			var ox := cos(ang) * (w + thick) * (1.0 + 0.07 * sin(frac * TAU * 5.0 + float(s_idx)))
			var oy := sin(ang) * (h + thick * 0.96 * hood_rib)
			if k == 0 or k == arch_segs:
				oy = -0.35
			var oz := z - (0.48 if s_idx == 0 else (0.18 if s_idx == 1 else 0.0))
			out_ring.append(Vector3(ox, oy, oz))

		inner_rings.append(in_ring)
		outer_rings.append(out_ring)

	# 1) Mặt trước bo dày của vòm cổng (UV theo chiều cao Y)
	for k in arch_segs:
		var o0: Vector3 = outer_rings[0][k]
		var o1: Vector3 = outer_rings[0][k + 1]
		var m0: Vector3 = inner_rings[0][k]
		var m1: Vector3 = inner_rings[0][k + 1]
		var c_o := Color(0.94, 0.89, 0.83)
		var c_m := Color(0.78, 0.72, 0.65)
		_emit_tri_facing(st_arch, o0, m0, m1, Vector2(o0.x * 0.35, o0.y * 0.42), Vector2(m0.x * 0.35, m0.y * 0.42), Vector2(m1.x * 0.35, m1.y * 0.42), c_o, c_m, c_m, Vector3(0.0, 0.2, 1.0))
		_emit_tri_facing(st_arch, o0, m1, o1, Vector2(o0.x * 0.35, o0.y * 0.42), Vector2(m1.x * 0.35, m1.y * 0.42), Vector2(o1.x * 0.35, o1.y * 0.42), c_o, c_m, c_o, Vector3(0.0, 0.2, 1.0))

	# 2) Vỏ ngoài mái vòm đắp tầng ăn mượt ngược sâu vào thân ụ khổng lồ
	for s in 3:
		for k in arch_segs:
			var a0: Vector3 = outer_rings[s][k]
			var a1: Vector3 = outer_rings[s][k + 1]
			var b0: Vector3 = outer_rings[s + 1][k]
			var b1: Vector3 = outer_rings[s + 1][k + 1]
			var c_a: Color = tunnel_slices[s]["c_out"]
			var c_b: Color = tunnel_slices[s + 1]["c_out"]
			var mid := (a0 + a1 + b0 + b1) * 0.25
			var out_dir := Vector3(mid.x, maxf(0.2, mid.y), 0.35).normalized()
			_emit_tri_facing(st_arch, a0, a1, b1,
				Vector2((a0.x + a0.z) * 0.35, a0.y * 0.42),
				Vector2((a1.x + a1.z) * 0.35, a1.y * 0.42),
				Vector2((b1.x + b1.z) * 0.35, b1.y * 0.42),
				c_a, c_a, c_b, out_dir)
			_emit_tri_facing(st_arch, a0, b1, b0,
				Vector2((a0.x + a0.z) * 0.35, a0.y * 0.42),
				Vector2((b1.x + b1.z) * 0.35, b1.y * 0.42),
				Vector2((b0.x + b0.z) * 0.35, b0.y * 0.42),
				c_a, c_b, c_b, out_dir)

	# 3) Vành gờ đất nổi ôm theo cung cổng
	_emit_arch_collar_ridge(st_arch, ARCH_MOUTH_Z - 0.25, 2.50, 3.88, 0.56)
	_emit_arch_collar_ridge(st_arch, ARCH_MOUTH_Z - 1.35, 3.05, 4.55, 0.72)

	# 4) Thành trong đường hầm
	for s in tunnel_slices.size() - 1:
		var target_st := st_arch if s <= 2 else st_int
		var c0: Color = tunnel_slices[s]["c_in"]
		var c1: Color = tunnel_slices[s + 1]["c_in"]
		for k in arch_segs:
			var p00: Vector3 = inner_rings[s][k]
			var p10: Vector3 = inner_rings[s][k + 1]
			var p11: Vector3 = inner_rings[s + 1][k + 1]
			var p01: Vector3 = inner_rings[s + 1][k]
			var u0 := float(k) / float(arch_segs) * 4.0
			var u1 := float(k + 1) / float(arch_segs) * 4.0
			var v0 := float(s) * 0.85
			var v1 := float(s + 1) * 0.85
			var mid := (p00 + p10 + p11 + p01) * 0.25
			var in_dir := Vector3(-mid.x, 1.0 - mid.y, 0.0).normalized()
			_emit_tri_facing(target_st, p00, p01, p11, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), c0, c1, c1, in_dir)
			_emit_tri_facing(target_st, p00, p11, p10, Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), c0, c1, c0, in_dir)

	# 5) Vách đáy hang tối sâu có tâm ửng hổ phách trầm dịu
	var back_ring: Array = inner_rings[tunnel_slices.size() - 1]
	var back_center := Vector3(0.0, 1.15, TUNNEL_BACK_Z - 0.15)
	var glow_center_col := Color(0.55, 0.30, 0.07)
	var glow_edge_col := Color(0.03, 0.02, 0.012)
	for k in arch_segs:
		var a: Vector3 = back_ring[k]
		var b: Vector3 = back_ring[k + 1]
		_emit_tri_facing(st_int, back_center, b, a,
			Vector2(0.5, 0.5), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
			glow_center_col, glow_edge_col, glow_edge_col, Vector3(0.0, 0.0, 1.0))
	_emit_tri_facing(st_int, back_center, back_ring[0], back_ring[arch_segs],
		Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
		glow_center_col, glow_edge_col, glow_edge_col, Vector3(0.0, 0.0, 1.0))

	# --- B. ÁP DỤNG RÕ NÉT tex_hive_comb (sáp lục giác nâu vàng sậm) ở vòm cổng & các khe nứt lộ tổ ---
	# 1) Vành sáp lục giác dày bọc viền ngoài & lòng vòm cổng hang (nhìn rõ từ cả camera xa lẫn cận cảnh)
	_emit_arch_comb_lining(st_comb, inner_rings[0], inner_rings[1], outer_rings[0])

	# 2) 5 mảng khe nứt lộ mảng sáp lục giác thật nổi hẳn trên mặt ngoài sườn ụ (có viền đất vỡ bao quanh)
	var comb_fissures := [
		{"theta": 1.32, "t": 0.28, "rx": 2.4, "ry": 1.7, "seed": 1.1},  # Khe lộ sáp phải trên cổng
		{"theta": 1.84, "t": 0.32, "rx": 2.6, "ry": 1.9, "seed": 2.4},  # Khe lộ sáp trái trên cổng
		{"theta": 1.54, "t": 0.56, "rx": 2.2, "ry": 1.6, "seed": 3.8},  # Mảng sáp tầng trên mặt tiền
		{"theta": 0.72, "t": 0.36, "rx": 2.3, "ry": 1.6, "seed": 5.2},  # Khe sáp sườn phải
		{"theta": 2.42, "t": 0.38, "rx": 2.3, "ry": 1.7, "seed": 6.6},  # Khe sáp sườn trái
	]
	for cf in comb_fissures:
		var surf := _mound_surface_with_normal(cf["theta"], cf["t"])
		_emit_exposed_comb_fissure(st_arch, st_comb, surf["pos"], surf["normal"], cf["rx"], cf["ry"], cf["seed"])

	# 3) Các cụm hốc tổ lục giác xếp chùm trên sườn ụ khổng lồ
	var cluster_specs := [
		{"theta": 1.12, "t": 0.48, "scale": 1.55, "warm": true},
		{"theta": 2.04, "t": 0.52, "scale": 1.65, "warm": true},
		{"theta": 1.58, "t": 0.74, "scale": 1.40, "warm": true},
		{"theta": 0.44, "t": 0.38, "scale": 1.45, "warm": false},
		{"theta": 2.68, "t": 0.40, "scale": 1.50, "warm": false},
		{"theta": 3.85, "t": 0.56, "scale": 1.45, "warm": false},
		{"theta": 5.30, "t": 0.54, "scale": 1.40, "warm": false},
	]
	for cs in cluster_specs:
		var surf := _mound_surface_with_normal(cs["theta"], cs["t"])
		_emit_hive_cavity_cluster(st_arch, st_int, surf["pos"], surf["normal"], cs["scale"], cs["warm"])

	st_arch.generate_normals()
	var arch_mesh := st_arch.commit()
	arch_mesh.surface_set_material(0, mat_arch)

	st_int.generate_normals()
	var int_mesh := st_int.commit()
	int_mesh.surface_set_material(0, mat_interior)

	st_comb.generate_normals()
	var comb_mesh := st_comb.commit()
	comb_mesh.surface_set_material(0, mat_comb)

	return {"arch_vents": arch_mesh, "interior": int_mesh, "comb": comb_mesh}


## Dựng vành sáp ong lục giác (tex_hive_comb) ôm cả mép trước lẫn lòng vòm cổng hang để nhìn rõ ngay từ xa.
static func _emit_arch_comb_lining(st_comb: SurfaceTool, ring_front: Array, ring_back: Array, ring_outer: Array) -> void:
	var segs := ring_front.size() - 1
	for k in segs:
		var a0: Vector3 = ring_front[k]
		var a1: Vector3 = ring_front[k + 1]
		var b0: Vector3 = ring_back[k]
		var b1: Vector3 = ring_back[k + 1]
		var o0: Vector3 = ring_outer[k]
		var o1: Vector3 = ring_outer[k + 1]

		# Viền mặt trước nhô ra ngoài +0.10m phủ ~40% bề dày vành cổng (nhìn từ camera 30° thấy rõ vân lục giác!)
		var brim0 := a0.lerp(o0, 0.42) + Vector3(0.0, 0.0, 0.10)
		var brim1 := a1.lerp(o1, 0.42) + Vector3(0.0, 0.0, 0.10)
		var center_f := Vector3(0.0, 1.1, a0.z)
		var center_b := Vector3(0.0, 1.1, b0.z)
		var lip0 := a0.lerp(center_f, 0.11) + Vector3(0.0, 0.0, 0.06)
		var lip1 := a1.lerp(center_f, 0.11) + Vector3(0.0, 0.0, 0.06)
		var deep0 := b0.lerp(center_b, 0.08)
		var deep1 := b1.lerp(center_b, 0.08)

		# UV theo đơn vị mét (~1.4m mỗi ô texture 6x6 -> mỗi lỗ lục giác rộng ~23cm rõ nét!)
		var u0 := float(k) * 0.24
		var u1 := float(k + 1) * 0.24
		var col_bright := Color(1.00, 0.94, 0.84)
		var col_mid := Color(0.86, 0.78, 0.66)
		var col_deep := Color(0.48, 0.40, 0.30)

		# Mặt trước hướng +Z của viền sáp cổng
		_emit_tri_facing(st_comb, brim0, lip0, lip1, Vector2(u0, 0.0), Vector2(u0, 0.55), Vector2(u1, 0.55), col_mid, col_bright, col_bright, Vector3(0.0, 0.15, 1.0))
		_emit_tri_facing(st_comb, brim0, lip1, brim1, Vector2(u0, 0.0), Vector2(u1, 0.55), Vector2(u1, 0.0), col_mid, col_bright, col_mid, Vector3(0.0, 0.15, 1.0))

		# Lòng sáp mặt trong cửa hang
		var mid := (lip0 + lip1 + deep0 + deep1) * 0.25
		var in_dir := Vector3(-mid.x, 1.1 - mid.y, 0.0).normalized()
		_emit_tri_facing(st_comb, lip0, deep0, deep1, Vector2(u0, 0.55), Vector2(u0, 1.35), Vector2(u1, 1.35), col_bright, col_deep, col_deep, in_dir)
		_emit_tri_facing(st_comb, lip0, deep1, lip1, Vector2(u0, 0.55), Vector2(u1, 1.35), Vector2(u1, 0.55), col_bright, col_deep, col_bright, in_dir)


## Dựng một khe vỡ trên vỏ đất để lộ hẳn mảng sáp lục giác (tex_hive_comb) nổi trên bề mặt sườn ụ,
## bao quanh bởi gờ đất vỡ gồ ghề (không bao giờ bị thân ụ che khuất!).
static func _emit_exposed_comb_fissure(st_rim: SurfaceTool, st_comb: SurfaceTool,
		center: Vector3, normal: Vector3, rx: float, ry: float, seed_val: float) -> void:
	var n := normal.normalized()
	var ref_up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var right := ref_up.cross(n).normalized()
	var up := n.cross(right).normalized()

	var segs := 14
	var outer_ring: Array[Vector3] = []
	var lip_ring: Array[Vector3] = []
	var comb_ring: Array[Vector3] = []

	for i in segs:
		var ang := float(i) / float(segs) * TAU
		var wob := 0.84 + 0.18 * sin(ang * 3.0 + seed_val) + 0.10 * cos(ang * 5.0 - seed_val * 1.4)
		var dx := cos(ang) * rx * wob
		var dy := sin(ang) * ry * wob
		var offset := right * dx + up * dy
		# Vành ngoài ăn sâu vào vỏ đất -> gờ đất vỡ nhô ra +0.62m -> mảng sáp nằm nổi +0.34m rõ ràng!
		outer_ring.append(center + offset * 1.42 - n * 0.45)
		lip_ring.append(center + offset * 1.04 + n * 0.62)
		comb_ring.append(center + offset * 0.88 + n * 0.34)

	var comb_center := center + n * 0.42
	var c_skirt := Color(0.86, 0.81, 0.75)
	var c_lip := Color(0.98, 0.93, 0.86)
	var c_in_lip := Color(0.58, 0.48, 0.38)
	var c_comb_hi := Color(1.00, 0.94, 0.82)
	var c_comb_edge := Color(0.74, 0.65, 0.52)

	for i in segs:
		var nxt := (i + 1) % segs
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(nxt) / float(segs) * TAU
		var u0 := float(i) / float(segs) * 3.2
		var u1 := float(i + 1) / float(segs) * 3.2

		# Gờ đất vỡ bao quanh khe sáp
		var out_dir := ((lip_ring[i] + lip_ring[nxt]) * 0.5 - center + n * 0.7).normalized()
		_emit_tri_facing(st_rim, outer_ring[i], outer_ring[nxt], lip_ring[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.55), c_skirt, c_skirt, c_lip, out_dir)
		_emit_tri_facing(st_rim, outer_ring[i], lip_ring[nxt], lip_ring[i], Vector2(u0, 0.0), Vector2(u1, 0.55), Vector2(u0, 0.55), c_skirt, c_lip, c_lip, out_dir)
		# Thành vát trong của gờ đất vỡ ôm lấy mảng sáp
		var in_dir := (center - (lip_ring[i] + lip_ring[nxt]) * 0.5 + n * 0.4).normalized()
		_emit_tri_facing(st_rim, lip_ring[i], lip_ring[nxt], comb_ring[nxt], Vector2(u0, 0.55), Vector2(u1, 0.55), Vector2(u1, 0.85), c_lip, c_lip, c_in_lip, in_dir)
		_emit_tri_facing(st_rim, lip_ring[i], comb_ring[nxt], comb_ring[i], Vector2(u0, 0.55), Vector2(u1, 0.85), Vector2(u0, 0.85), c_lip, c_in_lip, c_in_lip, in_dir)

		# Mảng sáp ong lục giác (tex_hive_comb) nổi rõ, tỉ lệ ~1.5 ô texture dọc ngang (ô lục giác to dễ đọc)
		var uv_c := Vector2(0.75, 0.75)
		var uv0 := Vector2(0.75 + cos(a0) * 0.68, 0.75 + sin(a0) * 0.55)
		var uv1 := Vector2(0.75 + cos(a1) * 0.68, 0.75 + sin(a1) * 0.55)
		_emit_tri_facing(st_comb, comb_center, comb_ring[i], comb_ring[nxt], uv_c, uv0, uv1, c_comb_hi, c_comb_edge, c_comb_edge, n)


static func _emit_arch_collar_ridge(st: SurfaceTool, z_center: float, w: float, h: float, radius: float) -> void:
	var segs := 14
	var sides := 7
	var pts: Array = []
	var radii: Array = []
	for k in segs + 1:
		var frac := float(k) / float(segs)
		var ang := PI * (1.0 - frac)
		var x := cos(ang) * w
		var y := sin(ang) * h + 0.18 * pow(sin(ang), 2.5)
		if k == 0 or k == segs:
			y = -0.30
		var z := z_center - 0.35 * sin(ang)
		pts.append(Vector3(x, y, z))
		radii.append(radius * (0.65 + 0.55 * sin(ang)))

	var rings: Array = []
	var prev_up := Vector3(0.0, 0.0, 1.0)
	for i in pts.size():
		var p: Vector3 = pts[i]
		var r: float = radii[i]
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		var right := tangent.cross(prev_up).normalized()
		var up := right.cross(tangent).normalized()
		var ring: Array[Vector3] = []
		for s in sides:
			var a := float(s) / float(sides) * TAU
			var wob := 1.0 + 0.14 * sin(a * 3.0 + float(i))
			ring.append(p + (right * cos(a) + up * sin(a)) * (r * wob))
		rings.append(ring)

	var col_base := Color(0.84, 0.78, 0.72)
	var col_top := Color(0.98, 0.93, 0.87)
	for i in pts.size() - 1:
		var c0 := col_base.lerp(col_top, sin(float(i) / float(pts.size() - 1) * PI))
		var c1 := col_base.lerp(col_top, sin(float(i + 1) / float(pts.size() - 1) * PI))
		var mid_axis: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for s in sides:
			var nxt := (s + 1) % sides
			var p00: Vector3 = rings[i][s]
			var p10: Vector3 = rings[i][nxt]
			var p11: Vector3 = rings[i + 1][nxt]
			var p01: Vector3 = rings[i + 1][s]
			var out_dir := ((p00 + p10 + p11 + p01) * 0.25 - mid_axis).normalized()
			_emit_tri_facing(st, p00, p10, p11, Vector2((p00.x + p00.z) * 0.35, p00.y * 0.42), Vector2((p10.x + p10.z) * 0.35, p10.y * 0.42), Vector2((p11.x + p11.z) * 0.35, p11.y * 0.42), c0, c0, c1, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2((p00.x + p00.z) * 0.35, p00.y * 0.42), Vector2((p11.x + p11.z) * 0.35, p11.y * 0.42), Vector2((p01.x + p01.z) * 0.35, p01.y * 0.42), c0, c1, c1, out_dir)


static func _emit_hive_cavity_cluster(st_rim: SurfaceTool, st_hole: SurfaceTool,
		center: Vector3, normal: Vector3, scale: float, warm_hint: bool) -> void:
	var n := normal.normalized()
	var ref_up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var right := ref_up.cross(n).normalized()
	var up := n.cross(right).normalized()

	var sub_holes := [
		{"off": Vector2(0.0, 0.14),   "r": 0.44},
		{"off": Vector2(-0.58, -0.26), "r": 0.35},
		{"off": Vector2(0.56, -0.22),  "r": 0.32},
		{"off": Vector2(0.10, -0.64),  "r": 0.25},
	]
	for sh in sub_holes:
		var off: Vector2 = sh["off"] * scale
		var hr: float = sh["r"] * scale
		var h_center := center + right * off.x + up * off.y
		_emit_hex_nest_hole(st_rim, st_hole, h_center, right, up, n, hr, warm_hint)


static func _emit_hex_nest_hole(st_rim: SurfaceTool, st_hole: SurfaceTool,
		center: Vector3, right: Vector3, up: Vector3, n: Vector3, radius: float, warm_hint: bool) -> void:
	var segs := 6
	var r_skirt := radius * 1.85
	var r_lip := radius * 1.12
	var r_inner := radius * 0.78

	var ring_skirt: Array[Vector3] = []
	var ring_lip: Array[Vector3] = []
	var ring_inner: Array[Vector3] = []
	var ring_deep: Array[Vector3] = []

	for i in segs:
		var ang := float(i) / float(segs) * TAU + 0.25
		var wob := 1.0 + 0.10 * sin(ang * 2.0 + center.y * 2.1)
		var dir := right * cos(ang) + up * sin(ang)
		ring_skirt.append(center + dir * (r_skirt * wob) - n * 0.35)
		ring_lip.append(center + dir * (r_lip * wob) + n * 0.32)
		ring_inner.append(center + dir * (r_inner * wob) + n * 0.16)
		ring_deep.append(center + dir * (r_inner * 0.72 * wob) - n * 0.75)

	var c_skirt := Color(0.88, 0.83, 0.77)
	var c_lip := Color(0.96, 0.90, 0.83)
	var c_in_lip := Color(0.50, 0.42, 0.34)
	var c_wall := Color(0.09, 0.06, 0.04)
	var c_core := Color(0.28, 0.15, 0.04) if warm_hint else Color(0.03, 0.02, 0.015)
	var core_pt := center - n * 0.92

	for i in segs:
		var nxt := (i + 1) % segs
		var u0 := float(i) / float(segs) * 1.6
		var u1 := float(i + 1) / float(segs) * 1.6
		var out_dir := ((ring_lip[i] + ring_lip[nxt]) * 0.5 - center + n * 0.85).normalized()
		_emit_tri_facing(st_rim, ring_skirt[i], ring_skirt[nxt], ring_lip[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.5), c_skirt, c_skirt, c_lip, out_dir)
		_emit_tri_facing(st_rim, ring_skirt[i], ring_lip[nxt], ring_lip[i], Vector2(u0, 0.0), Vector2(u1, 0.5), Vector2(u0, 0.5), c_skirt, c_lip, c_lip, out_dir)
		_emit_tri_facing(st_rim, ring_lip[i], ring_lip[nxt], ring_inner[nxt], Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, 0.8), c_lip, c_lip, c_in_lip, n)
		_emit_tri_facing(st_rim, ring_lip[i], ring_inner[nxt], ring_inner[i], Vector2(u0, 0.5), Vector2(u1, 0.8), Vector2(u0, 0.8), c_lip, c_in_lip, c_in_lip, n)

		var in_dir := (center - (ring_inner[i] + ring_inner[nxt]) * 0.5).normalized()
		_emit_tri_facing(st_hole, ring_inner[i], ring_inner[nxt], ring_deep[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), c_wall, c_wall, c_core, in_dir)
		_emit_tri_facing(st_hole, ring_inner[i], ring_deep[nxt], ring_deep[i], Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), c_wall, c_core, c_core, in_dir)
		_emit_tri_facing(st_hole, core_pt, ring_deep[nxt], ring_deep[i], Vector2(0.5, 0.5), Vector2(1.0, 0.0), Vector2(0.0, 0.0), c_core, c_wall, c_wall, n)


# ==============================================================================
# 3. 3 RỄ CÂY TO CỔ THỤ BÁM SÁT MẶT ĐẤT Ở CHÂN Ụ LỚN (DryRoots)
# ==============================================================================

static func _build_ground_roots_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Rễ 1: Rễ to bò thấp bên trái chân cổng hang
	_emit_root_tube(st, [
		Vector3(-3.10, 0.95, 18.0),
		Vector3(-4.50, 0.62, 19.2),
		Vector3(-6.40, 0.36, 20.1),
		Vector3(-8.60, 0.20, 19.9),
		Vector3(-10.8, 0.02, 20.6),
		Vector3(-12.6, -0.28, 21.2),
	], [0.68, 0.62, 0.52, 0.40, 0.25, 0.10], 7)

	# Rễ 2: Rễ to bò thấp bên phải chân ụ + 1 nhánh rẽ sát đất
	_emit_root_tube(st, [
		Vector3(3.40, 0.88, 17.9),
		Vector3(5.20, 0.55, 19.0),
		Vector3(7.50, 0.32, 19.5),
		Vector3(9.80, 0.16, 19.0),
		Vector3(11.9, -0.02, 19.7),
		Vector3(13.6, -0.28, 20.2),
	], [0.70, 0.60, 0.50, 0.38, 0.24, 0.10], 7)

	_emit_root_tube(st, [
		Vector3(7.30, 0.30, 19.4),
		Vector3(8.50, 0.16, 20.8),
		Vector3(9.80, -0.22, 21.9),
	], [0.32, 0.22, 0.09], 6)

	# Rễ 3: Rễ to bám sát nền bên sườn trái-ngoài
	_emit_root_tube(st, [
		Vector3(-15.5, 0.85, 6.2),
		Vector3(-17.8, 0.48, 7.6),
		Vector3(-19.9, 0.24, 8.2),
		Vector3(-21.8, -0.05, 9.2),
		Vector3(-23.2, -0.28, 10.0),
	], [0.66, 0.55, 0.42, 0.28, 0.10], 7)

	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


static func _emit_root_tube(st: SurfaceTool, pts: Array, radii: Array, sides: int) -> void:
	if pts.size() < 2:
		return
	var rings: Array = []
	var prev_up := Vector3.UP

	for i in pts.size():
		var p: Vector3 = pts[i]
		var r: float = radii[i]
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()

		if absf(tangent.dot(prev_up)) > 0.94:
			prev_up = Vector3.RIGHT
		var right := tangent.cross(prev_up).normalized()
		var up := right.cross(tangent).normalized()
		prev_up = up

		var ring: Array[Vector3] = []
		for k in sides:
			var ang := float(k) / float(sides) * TAU
			var rib := 1.0 + 0.12 * sin(ang * 3.0 + float(i) * 0.9)
			ring.append(p + (right * cos(ang) + up * sin(ang) * 0.78) * (r * rib))
		rings.append(ring)

	var col_dark := Color(0.76, 0.68, 0.60)
	var col_light := Color(0.96, 0.90, 0.82)

	for i in pts.size() - 1:
		var t0 := float(i) / float(pts.size() - 1)
		var t1 := float(i + 1) / float(pts.size() - 1)
		var c0 := col_dark.lerp(col_light, sin(t0 * PI) * 0.85)
		var c1 := col_dark.lerp(col_light, sin(t1 * PI) * 0.85)
		var mid_axis: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for k in sides:
			var nxt := (k + 1) % sides
			var p00: Vector3 = rings[i][k]
			var p10: Vector3 = rings[i][nxt]
			var p11: Vector3 = rings[i + 1][nxt]
			var p01: Vector3 = rings[i + 1][k]

			var u0 := t0 * 3.6
			var u1 := t1 * 3.6
			var v0 := lerpf(0.05, 0.43, float(k) / float(sides))
			var v1 := lerpf(0.05, 0.43, float(k + 1) / float(sides))
			var out_dir := ((p00 + p10 + p11 + p01) * 0.25 - mid_axis).normalized()

			_emit_tri_facing(st, p00, p10, p11, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), c0, c0, c1, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), c0, c1, c1, out_dir)


# ==============================================================================
# 4. ĐÁ CUỘI CHÂN Ụ & BẬC ĐÁ NGƯỠNG CỬA HANG (BaseRocks)
# ==============================================================================

static func _build_rocks_and_threshold_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rocks := [
		# Hai bên ngưỡng cửa hang (cỡ vừa hợp cổng hang)
		{"p": Vector3(-3.05, 0.16, 19.75), "s": Vector3(1.05, 0.65, 0.90), "seed": 1.1},
		{"p": Vector3(-4.05, 0.08, 20.45), "s": Vector3(0.68, 0.38, 0.60), "seed": 2.3},
		{"p": Vector3(3.15, 0.18, 19.65),  "s": Vector3(1.12, 0.68, 0.92), "seed": 3.7},
		{"p": Vector3(4.10, 0.08, 20.40),  "s": Vector3(0.64, 0.36, 0.56), "seed": 4.9},
		# Phiến đá phẳng nhỏ dẫn bước vào cửa hang
		{"p": Vector3(-0.68, -0.02, 19.85), "s": Vector3(0.75, 0.14, 0.54), "seed": 5.4},
		{"p": Vector3(0.58, -0.02, 20.45),  "s": Vector3(0.70, 0.13, 0.50), "seed": 6.2},
		{"p": Vector3(-0.15, -0.03, 21.15), "s": Vector3(0.62, 0.11, 0.46), "seed": 7.1},
		# Tảng đá hòa mép quanh chu vi chân ụ khổng lồ (~38m)
		{"p": Vector3(11.8, 0.22, 15.6),  "s": Vector3(1.90, 1.05, 1.60), "seed": 8.4},
		{"p": Vector3(17.2, 0.18, 8.4),   "s": Vector3(2.10, 1.20, 1.75), "seed": 9.1},
		{"p": Vector3(19.4, 0.16, 0.8),   "s": Vector3(1.65, 0.90, 1.45), "seed": 10.3},
		{"p": Vector3(17.6, 0.22, -8.2),  "s": Vector3(2.20, 1.25, 1.85), "seed": 11.7},
		{"p": Vector3(10.8, 0.18, -15.8), "s": Vector3(1.95, 1.05, 1.60), "seed": 12.2},
		{"p": Vector3(0.8, 0.24, -18.8),  "s": Vector3(2.35, 1.30, 1.90), "seed": 13.5},
		{"p": Vector3(-11.4, 0.22, -15.4),"s": Vector3(2.05, 1.15, 1.75), "seed": 14.8},
		{"p": Vector3(-18.2, 0.18, -6.5), "s": Vector3(2.25, 1.25, 1.85), "seed": 15.6},
		{"p": Vector3(-19.0, 0.16, 3.6),  "s": Vector3(1.70, 0.95, 1.48), "seed": 16.4},
		{"p": Vector3(-15.2, 0.22, 12.2), "s": Vector3(2.10, 1.18, 1.68), "seed": 17.9},
	]

	for rk in rocks:
		_emit_rock_poly(st, rk["p"], rk["s"], rk["seed"])

	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


static func _emit_rock_poly(st: SurfaceTool, pos: Vector3, scale: Vector3, seed_val: float) -> void:
	var stacks := 4
	var slices := 7
	var rings: Array = []

	for j in stacks + 1:
		var phi := lerpf(0.14, PI - 0.14, float(j) / float(stacks))
		var ring: Array[Vector3] = []
		for i in slices:
			var theta := float(i) / float(slices) * TAU
			var d := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var facet := 0.84 \
				+ 0.16 * sin(theta * 2.0 + seed_val) \
				+ 0.12 * cos(phi * 3.0 - seed_val * 1.3) \
				+ 0.08 * sin((theta + phi) * 4.0 + seed_val * 2.1)
			var local_p := Vector3(d.x * scale.x, d.y * scale.y, d.z * scale.z) * facet
			if local_p.y < -scale.y * 0.25:
				local_p.y = -scale.y * 0.25
			ring.append(pos + local_p)
		rings.append(ring)

	var c_low := Color(0.80, 0.75, 0.70)
	var c_high := Color(0.98, 0.94, 0.89)

	for j in stacks:
		var f0 := 1.0 - float(j) / float(stacks)
		var f1 := 1.0 - float(j + 1) / float(stacks)
		var c0 := c_low.lerp(c_high, f0)
		var c1 := c_low.lerp(c_high, f1)
		for i in slices:
			var nxt := (i + 1) % slices
			var p00: Vector3 = rings[j][i]
			var p10: Vector3 = rings[j][nxt]
			var p11: Vector3 = rings[j + 1][nxt]
			var p01: Vector3 = rings[j + 1][i]

			var u0 := 0.1 + float(i) / float(slices) * 0.8
			var u1 := 0.1 + float(i + 1) / float(slices) * 0.8
			var v0 := lerpf(0.36, 0.54, float(j) / float(stacks))
			var v1 := lerpf(0.36, 0.54, float(j + 1) / float(stacks))

			var out_dir := ((p00 + p10 + p11 + p01) * 0.25 - pos).normalized()
			_emit_tri_facing(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), c0, c0, c1, out_dir)
			_emit_tri_facing(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), c0, c1, c1, out_dir)

	var top_center := Vector3.ZERO
	for p in rings[0]:
		top_center += p
	top_center /= float(slices)
	for i in slices:
		var nxt := (i + 1) % slices
		_emit_tri_facing(st, top_center, rings[0][i], rings[0][nxt], Vector2(0.5, 0.45), Vector2(0.4, 0.45), Vector2(0.6, 0.45), c_high, c_high, c_high, Vector3.UP)


# ==============================================================================
# HÀM TIỆN ÍCH CHUNG (MATERIALS, MESH HELPERS, SCENE HELPERS)
# ==============================================================================

static func _merge_interior_meshes(a: ArrayMesh, b: ArrayMesh, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if a.get_surface_count() > 0:
		st.append_from(a, 0, Transform3D.IDENTITY)
	if b.get_surface_count() > 0:
		st.append_from(b, 0, Transform3D.IDENTITY)
	var merged := st.commit()
	merged.surface_set_material(0, mat)
	return merged


static func _emit_quad_outward(st: SurfaceTool, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3,
		uv00: Vector2, uv10: Vector2, uv11: Vector2, uv01: Vector2,
		c00: Color, c10: Color, c11: Color, c01: Color) -> void:
	var center := (p00 + p10 + p11 + p01) * 0.25
	var outward := Vector3(center.x, maxf(0.25, center.y * 0.35), center.z).normalized()
	_emit_tri_facing(st, p00, p10, p11, uv00, uv10, uv11, c00, c10, c11, outward)
	_emit_tri_facing(st, p00, p11, p01, uv00, uv11, uv01, c00, c11, c01, outward)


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


static func _make_see_through_mat(shader: Shader, tex: Texture2D, tint: Color, use_vcol: bool, uv_scale: Vector3) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if tex != null:
		mat.set_shader_parameter(&"albedo_texture", tex)
	mat.set_shader_parameter(&"albedo_color", tint)
	mat.set_shader_parameter(&"use_vertex_color", use_vcol)
	mat.set_shader_parameter(&"uv1_scale", uv_scale)
	mat.set_shader_parameter(&"fade_opacity", 0.35)
	mat.set_shader_parameter(&"fade_shadow", false)
	mat.set_shader_parameter(&"auto_fade", false)
	mat.set_shader_parameter(&"wind_strength", 0.0)
	return mat


static func _save_mesh(mesh: ArrayMesh, path: String) -> ArrayMesh:
	var err := ResourceSaver.save(mesh, path)
	assert(err == OK, "Không lưu được mesh %s (err=%d)" % [path, err])
	mesh.take_over_path(path)
	return load(path) as ArrayMesh


static func _add(parent: Node, node: Node, owner_root: Node) -> void:
	parent.add_child(node)
	node.owner = owner_root


static func _add_mesh_node(parent: Node3D, owner_root: Node, node_name: String, mesh: Mesh, shadow_mode: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = shadow_mode
	_add(parent, mi, owner_root)
	return mi


static func _add_collider(parent: Node3D, owner_root: Node, node_name: String, shape: Shape3D, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = node_name
	cs.shape = shape
	cs.position = pos
	_add(parent, cs, owner_root)
	return cs
