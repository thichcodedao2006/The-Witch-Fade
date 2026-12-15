@tool
extends EditorScript

## Dựng trọn bộ Scene Hang động Người giữ lễ (tuyến tính 3 khoang ~48 m) + Cửa hang bên thác nước:
##   - res://levels/level1/ritual_keeper_cave.tscn                (Scene hang 3 khoang hoàn chỉnh: Ẩn cư → Câu đố cửa cổ → Giếng Thiêng)
##   - res://scenes/objects/ritual_cave/ritual_cave_entrance.tscn (Cửa hang đá đặt bên khe suối cạnh thác trên wood.tscn)
##   - res://assets/meshes/ritual_cave/*.tres                     (7 mesh gộp tối ưu, tái sử dụng 100% texture đá/vỏ cây/hạt có sẵn)
##   - Biểu tượng pixel-art 32×32 cho 4 giai đoạn sinh trưởng + bia phù điêu 128×40 + icon Nước Thần
##
## Chạy lại trong Godot Editor: mở file trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/ritual_cave"
const ENTRANCE_DIR := "res://scenes/objects/ritual_cave"
const CAVE_SCENE_PATH := "res://levels/level1/ritual_keeper_cave.tscn"
const ENTRANCE_SCENE_PATH := "res://scenes/objects/ritual_cave/ritual_cave_entrance.tscn"
const WOOD_SCENE_PATH := "res://levels/level1/wood.tscn"

const TEX_PLASTER_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_BaseColor.png"
const TEX_PLASTER_NORMAL := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_Normal.png"
const TEX_PLASTER_ORM := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_ORM.png"
const TEX_ROCK_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png"
const TEX_BARK_ALBEDO := "res://assets/nature_pack/Bark_TwistedTree.png"
const TEX_BARK_NORMAL := "res://assets/nature_pack/Bark_TwistedTree_Normal.png"
const TEX_SPARKLE_PATH := "res://assets/meshes/checkpoint/tex_checkpoint_sparkle.tres"
const SHADER_WALL_ST := "res://assets/shaders/world/hive_wall_see_through.gdshader"

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const CAMERA_SCENE_PATH := "res://scenes/camera/game_camera.tscn"
const HUD_SCENE_PATH := "res://ui/scenes/hud/hud.tscn"
const TRANSITION_SCRIPT := "res://scripts/area/area_transition_zone.gd"
const INTERACTABLE_SCRIPT := "res://scripts/area/interactable.gd"
const PEDESTAL_SCRIPT := "res://scripts/objects/ritual_cave/cave_puzzle_pedestal.gd"
const PUZZLE_CTRL_SCRIPT := "res://scripts/objects/ritual_cave/cave_door_puzzle_controller.gd"
const WELL_SCRIPT := "res://scripts/objects/ritual_cave/sacred_well.gd"
const AREA_AUDIO_SCRIPT := "res://scripts/audio/area_audio.gd"
const CAVE_MUSIC_PATH := "res://assets/audio/Dfrank - A mysterious pass.wav"
const PCAM_SCRIPT := "res://addons/phantom_camera/scripts/phantom_camera/phantom_camera_3d.gd"
const PCAM_TWEEN_SCRIPT := "res://addons/phantom_camera/scripts/resources/tween_resource.gd"
const PCAM_CAM3D_SCRIPT := "res://addons/phantom_camera/scripts/resources/camera_3d_resource.gd"

const GRID_X_MIN := -14.0
const GRID_X_MAX := 14.0
const GRID_Z_MIN := -36.0
const GRID_Z_MAX := 25.0
const STEP := 1.25
const WALL_H := 8.6
const WALL_BAND := 3.6


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENTRANCE_DIR))

	var tex_plaster := load(TEX_PLASTER_ALBEDO) as Texture2D
	var tex_plaster_n := load(TEX_PLASTER_NORMAL) as Texture2D
	var tex_plaster_orm := load(TEX_PLASTER_ORM) as Texture2D
	var tex_rock := load(TEX_ROCK_ALBEDO) as Texture2D
	var tex_bark := load(TEX_BARK_ALBEDO) as Texture2D
	var tex_bark_n := load(TEX_BARK_NORMAL) as Texture2D
	var tex_sparkle := load(TEX_SPARKLE_PATH) as Texture2D
	var wall_shader := load(SHADER_WALL_ST) as Shader

	assert(tex_plaster != null and tex_rock != null and tex_bark != null, "Thiếu texture nền đá/vỏ cây!")

	# 1. Tạo các icon pixel-art nhỏ (4 biểu tượng sinh trưởng + bia phù điêu)
	var sym_textures := _build_symbol_textures()
	var relief_tex := _build_relief_texture()

	# 2. Vật liệu (tái sử dụng 100% texture đá/gỗ có sẵn)
	var mat_floor := _make_floor_material(tex_plaster, tex_plaster_n, tex_plaster_orm)
	var mat_walls := _make_wall_material(wall_shader, tex_plaster)
	var mat_stone := _make_carved_stone_material(tex_rock, tex_plaster_n, tex_plaster_orm)
	var mat_bark := _make_bark_material(tex_bark, tex_bark_n)
	var mat_props := _make_matte_props_material(tex_plaster_n)
	var mat_water := _make_sacred_water_material()

	# 3. Sinh lưới SDF hang 3 khoang gọn nhẹ
	var terrain := _build_cave_floor_and_walls(mat_floor, mat_walls)
	var floor_mesh := _save_mesh(terrain.floor_mesh, MESH_DIR + "/cave_floor.tres")
	var walls_mesh := _save_mesh(terrain.walls_mesh, MESH_DIR + "/cave_walls.tres")

	var roots_props_mesh := _save_mesh(_build_roots_and_hideout_mesh(mat_bark, mat_stone, mat_props), MESH_DIR + "/cave_roots_and_props.tres")
	var door_mesh := _save_mesh(_build_ancient_door_mesh(mat_stone), MESH_DIR + "/cave_ancient_door.tres")
	var pedestal_mesh := _save_mesh(_build_pedestal_mesh(mat_stone), MESH_DIR + "/cave_puzzle_pedestal.tres")
	var well_mesh := _save_mesh(_build_sacred_well_mesh(mat_stone, mat_water), MESH_DIR + "/cave_sacred_well.tres")
	var entrance_mesh := _save_mesh(_build_cave_entrance_mesh(mat_stone, mat_bark), MESH_DIR + "/cave_entrance_arch.tres")

	# 4. Lắp ráp Scene Hang động Người giữ lễ
	var cave_root := _assemble_cave_scene(
		floor_mesh, walls_mesh, roots_props_mesh, door_mesh, pedestal_mesh, well_mesh,
		terrain.floor_col_faces, terrain.wall_col_faces,
		sym_textures, relief_tex, tex_sparkle, mat_stone
	)
	var cave_packed := PackedScene.new()
	assert(cave_packed.pack(cave_root) == OK, "pack() cave thất bại")
	assert(ResourceSaver.save(cave_packed, CAVE_SCENE_PATH) == OK, "save() cave thất bại")
	cave_root.free()

	# 5. Lắp ráp Scene Cửa hang bên thác nước (đặt lên wood.tscn)
	var ent_root := _assemble_entrance_scene(entrance_mesh)
	var ent_packed := PackedScene.new()
	assert(ent_packed.pack(ent_root) == OK, "pack() entrance thất bại")
	assert(ResourceSaver.save(ent_packed, ENTRANCE_SCENE_PATH) == OK, "save() entrance thất bại")
	ent_root.free()

	var total_tris := _count_tris(floor_mesh) + _count_tris(walls_mesh) + _count_tris(roots_props_mesh) \
		+ _count_tris(door_mesh) + _count_tris(pedestal_mesh) * 4 + _count_tris(well_mesh) + _count_tris(entrance_mesh)
	print("RitualCave: đã dựng %s & %s | tris: floor=%d, walls=%d, props=%d, door=%d, ped=%d×4, well=%d, entrance=%d (tổng=%d)" % [
		CAVE_SCENE_PATH, ENTRANCE_SCENE_PATH,
		_count_tris(floor_mesh), _count_tris(walls_mesh), _count_tris(roots_props_mesh),
		_count_tris(door_mesh), _count_tris(pedestal_mesh), _count_tris(well_mesh),
		_count_tris(entrance_mesh), total_tris
	])


# ==============================================================================
# 1. SDF BỐ CỤC HANG 3 KHOANG TUYẾN TÍNH (+Z CỬA HANG → -Z GIẾNG THIÊNG)
# ==============================================================================
# Trả về < 0 bên trong vùng đi được, > 0 bên trong vách đá.
static func _eval_cave_sdf(x: float, z: float) -> float:
	# 1. Lối vào phía Nam: z = +21.5 .. +12.5, rộng 5.6 m (hx = 2.8)
	var d_ent := _sd_capsule_box(x, z, 0.0, 17.2, 2.75, 4.6)
	# 2. Khoang 1 (Góc ẩn cư Người giữ lễ): tâm (0, 7.6), rộng 14.8 m × dài 12.2 m
	var d_r1 := _sd_ellipse(x, z, 0.0, 7.6, 7.4, 6.1)
	# Hốc nhỏ góc Tây Khoang 1 (góc ngủ + lửa trại ấm cúng)
	var d_r1_west := _sd_ellipse(x, z, -5.2, 8.2, 3.0, 3.4)
	# 3. Hành lang nối Khoang 1 → Khoang 2: z = +1.8 .. -4.2, rộng 5.4 m
	var d_cor12 := _sd_capsule_box(x, z, 0.0, -1.2, 2.70, 3.6)
	# 4. Khoang 2 (Sảnh Cửa Cổ & Câu đố): tâm (0, -9.8), rộng 15.2 m × dài 11.6 m
	var d_r2 := _sd_ellipse(x, z, 0.0, -9.8, 7.6, 5.8)
	# 5. Ô cửa đá nối Khoang 2 → Khoang 3: z = -15.0 .. -18.2, rộng 4.4 m (khớp cánh cửa cổ)
	var d_door := _sd_capsule_box(x, z, 0.0, -16.6, 2.25, 2.2)
	# 6. Khoang 3 (Mật thất Giếng Thiêng): tâm (0, -24.4), hình tròn bán kính 7.3 m
	var d_r3 := _sd_ellipse(x, z, 0.0, -24.4, 7.3, 7.1)

	var d := _smin(d_ent, d_r1, 1.4)
	d = _smin(d, d_r1_west, 1.2)
	d = _smin(d, d_cor12, 1.3)
	d = _smin(d, d_r2, 1.4)
	d = minf(d, d_door)   # Giữ khung ô cửa vuông gọn để cánh cửa đá đóng khít 100%!
	d = _smin(d, d_r3, 1.1)

	# Gợn đá tự nhiên trên vách hang (giữ phẳng tại ô cửa z ∈ [-17.8..-15.2])
	var door_mask := clampf(absf(z + 16.5) - 1.3, 0.0, 1.5) / 1.5
	var wave := (sin(x * 0.55 + z * 0.42) * 0.34 + cos(x * 0.85 - z * 0.72) * 0.20) * door_mask
	return d + wave


static func _sd_ellipse(x: float, z: float, cx: float, cz: float, rx: float, rz: float) -> float:
	var dx := (x - cx) / rx
	var dz := (z - cz) / rz
	var len_n := sqrt(dx * dx + dz * dz)
	return (len_n - 1.0) * minf(rx, rz)


static func _sd_capsule_box(x: float, z: float, cx: float, cz: float, hx: float, hz: float) -> float:
	var qx := absf(x - cx) - hx
	var qz := absf(z - cz) - hz
	return Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length() + minf(maxf(qx, qz), 0.0)


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


# ==============================================================================
# 2. DỰNG SÀN & VÁCH HANG ĐÁ VÔI RÊU PHONG (SEE-THROUGH SHADER, GỌN NHẸ)
# ==============================================================================

static func _build_cave_floor_and_walls(mat_floor: Material, mat_walls: Material) -> Dictionary:
	var nx := int(round((GRID_X_MAX - GRID_X_MIN) / STEP))
	var nz := int(round((GRID_Z_MAX - GRID_Z_MIN) / STEP))

	var sdf: Array[float] = []
	sdf.resize((nx + 1) * (nz + 1))
	for iz in range(nz + 1):
		var z := GRID_Z_MIN + float(iz) * STEP
		for ix in range(nx + 1):
			var x := GRID_X_MIN + float(ix) * STEP
			sdf[iz * (nx + 1) + ix] = _eval_cave_sdf(x, z)

	var st_f := SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)

	var floor_col_faces := PackedVector3Array()
	var wall_col_faces := PackedVector3Array()

	for iz in range(nz):
		var z0 := GRID_Z_MIN + float(iz) * STEP
		var z1 := z0 + STEP
		for ix in range(nx):
			var x0 := GRID_X_MIN + float(ix) * STEP
			var x1 := x0 + STEP
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := (iz + 1) * (nx + 1) + ix
			var i11 := i01 + 1

			var d00 := sdf[i00]; var d10 := sdf[i10]
			var d01 := sdf[i01]; var d11 := sdf[i11]
			var d_min := minf(minf(d00, d10), minf(d01, d11))
			var d_max := maxf(maxf(d00, d10), maxf(d01, d11))

			# Bỏ qua hoàn toàn vùng đá đặc bên ngoài dải tường mỏng WALL_BAND
			if d_min > WALL_BAND + 0.6:
				continue

			# --- A. Sàn đi được (cho mọi ô chạm vào lòng hang d_min <= 0.45) ---
			if d_min <= 0.45:
				var fp00 := Vector3(x0, 0.0, z0)
				var fp10 := Vector3(x1, 0.0, z0)
				var fp11 := Vector3(x1, 0.0, z1)
				var fp01 := Vector3(x0, 0.0, z1)
				var fc00 := _floor_color(x0, z0, d00)
				var fc10 := _floor_color(x1, z0, d10)
				var fc11 := _floor_color(x1, z1, d11)
				var fc01 := _floor_color(x0, z1, d01)
				_emit_quad(st_f, fp00, fp10, fp11, fp01,
					Vector2(x0 * 0.22, z0 * 0.22), Vector2(x1 * 0.22, z0 * 0.22),
					Vector2(x1 * 0.22, z1 * 0.22), Vector2(x0 * 0.22, z1 * 0.22),
					fc00, fc10, fc11, fc01, Vector3.UP)
				# Floor collider
				floor_col_faces.append(fp00); floor_col_faces.append(fp10); floor_col_faces.append(fp11)
				floor_col_faces.append(fp00); floor_col_faces.append(fp11); floor_col_faces.append(fp01)

			# --- B. Vách hang đá vôi dựng đứng theo SDF (tường mỏng tối ưu) ---
			if d_max > -0.15:
				var h00 := _wall_height(x0, z0, d00)
				var h10 := _wall_height(x1, z0, d10)
				var h11 := _wall_height(x1, z1, d11)
				var h01 := _wall_height(x0, z1, d01)
				if maxf(maxf(h00, h10), maxf(h11, h01)) > 0.05:
					var wp00 := Vector3(x0, h00, z0)
					var wp10 := Vector3(x1, h10, z0)
					var wp11 := Vector3(x1, h11, z1)
					var wp01 := Vector3(x0, h01, z1)
					var wc00 := _wall_color(x0, z0, h00)
					var wc10 := _wall_color(x1, z0, h10)
					var wc11 := _wall_color(x1, z1, h11)
					var wc01 := _wall_color(x0, z1, h01)
					var n_est := (wp10 - wp00).cross(wp01 - wp00)
					var out_d := Vector3.UP if n_est.y >= 0.0 else Vector3.DOWN
					if absf(h10 - h00) + absf(h01 - h00) > 0.3:
						# Hướng pháp tuyến vào lòng hang (ngược gradient SDF)
						var gx := _eval_cave_sdf(x0 + 0.5, z0) - _eval_cave_sdf(x0 - 0.5, z0)
						var gz := _eval_cave_sdf(x0, z0 + 0.5) - _eval_cave_sdf(x0, z0 - 0.5)
						out_d = Vector3(-gx, 0.55, -gz).normalized()
					_emit_quad(st_w, wp00, wp10, wp11, wp01,
						Vector2(x0 * 0.24, (z0 + h00 * 0.6) * 0.24), Vector2(x1 * 0.24, (z0 + h10 * 0.6) * 0.24),
						Vector2(x1 * 0.24, (z1 + h11 * 0.6) * 0.24), Vector2(x0 * 0.24, (z1 + h01 * 0.6) * 0.24),
						wc00, wc10, wc11, wc01, out_d)

					# Sinh wall collider tại những ô chuyển tiếp mép tường (d cắt ngưỡng 0)
					if d_min < 0.25 and d_max > 0.10:
						var cy_top := 5.5
						var c00 := Vector3(x0, 0.0, z0)
						var c10 := Vector3(x1, 0.0, z0)
						var c11 := Vector3(x1, 0.0, z1)
						var c01 := Vector3(x0, 0.0, z1)
						# Dựng khối chặn thẳng đứng tại các ô vách biên
						var cx := (x0 + x1) * 0.5
						var cz := (z0 + z1) * 0.5
						if _eval_cave_sdf(cx, cz) > 0.05:
							_append_col_box(wall_col_faces, Vector3(cx, cy_top * 0.5, cz), Vector3(STEP * 0.96, cy_top, STEP * 0.96))

	# Thêm vũng nước suối nhỏ rỉ ở góc Đông Khoang 1 + phiến đá bước quanh Giếng Thiêng
	_add_flagstones_and_puddle(st_f)

	# Khung vòm đá cổ chạm khắc bao quanh ô Cánh cửa cổ (z = -15.6) ngay vào mesh tường
	_add_beveled_stone(st_w, Vector3(-2.55, 2.55, -15.6), Vector3(0.95, 5.2, 1.35),
		0.05, 0.96, Vector3.ZERO, 0.02, 601.0, Color(0.46, 0.52, 0.46), Color(0.76, 0.78, 0.74), 1.15)
	_add_beveled_stone(st_w, Vector3( 2.55, 2.55, -15.6), Vector3(0.95, 5.2, 1.35),
		0.05, 0.96, Vector3.ZERO, 0.02, 607.0, Color(0.46, 0.52, 0.46), Color(0.76, 0.78, 0.74), 1.15)
	_add_beveled_stone(st_w, Vector3( 0.00, 5.35, -15.6), Vector3(6.20, 1.15, 1.50),
		0.06, 0.98, Vector3.ZERO, 0.02, 613.0, Color(0.52, 0.56, 0.52), Color(0.80, 0.82, 0.78), 1.16)

	st_f.generate_normals()
	st_f.generate_tangents()
	var floor_mesh := st_f.commit()
	floor_mesh.surface_set_material(0, mat_floor)

	st_w.generate_normals()
	st_w.generate_tangents()
	var walls_mesh := st_w.commit()
	walls_mesh.surface_set_material(0, mat_walls)

	return {
		"floor_mesh": floor_mesh,
		"walls_mesh": walls_mesh,
		"floor_col_faces": floor_col_faces,
		"wall_col_faces": wall_col_faces,
	}


static func _wall_height(x: float, z: float, d: float) -> float:
	if d <= 0.0:
		return -0.25
	# Dốc đứng lên đỉnh vách rồi giữ phẳng nhẹ trên mép tường
	var t := clampf(d / 1.85, 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	var crag := sin(x * 0.45 + z * 0.35) * 0.55 + cos(x * 0.9 - z * 0.6) * 0.32
	# Hạ nhẹ vách Nam cửa hang để cảm giác mở ra ánh sáng thác nước
	var south_drop := 0.78 if z > 18.0 else 1.0
	return smooth * (WALL_H + crag) * south_drop


static func _floor_color(x: float, z: float, d: float) -> Color:
	var n := sin(x * 0.42 + z * 0.38) * 0.5 + 0.5
	# Nền đá vôi xám ấm hơi ẩm, rìa sát vách phủ rêu xanh sẫm tạo chiều sâu tương phản
	var base := Color(0.58, 0.58, 0.52).lerp(Color(0.46, 0.49, 0.44), n * 0.65)
	var rim_moss := clampf((d + 1.6) / 1.8, 0.0, 1.0)
	base = base.lerp(Color(0.28, 0.37, 0.30), rim_moss * 0.70)
	# Ánh ấm nhẹ quanh đống lửa Khoang 1 (-3.8, 8.6)
	var dist_fire := Vector2(x + 3.8, z - 8.6).length()
	if dist_fire < 5.0:
		base = base.lerp(Color(0.76, 0.60, 0.44), (1.0 - dist_fire / 5.0) * 0.48)
	# Sắc xanh ngọc dịu quanh Giếng Thiêng (0, -24.4)
	var dist_well := Vector2(x, z + 24.4).length()
	if dist_well < 5.8:
		base = base.lerp(Color(0.42, 0.72, 0.64), (1.0 - dist_well / 5.8) * 0.48)
	return base


static func _wall_color(x: float, z: float, h: float) -> Color:
	var ht := clampf(h / WALL_H, 0.0, 1.0)
	# Chân tường rêu ẩm đậm -> thân đá vôi xám tự nhiên -> đỉnh vách tối dần hòa vào bóng tối hang
	var bot := Color(0.28, 0.37, 0.31)
	var mid := Color(0.50, 0.52, 0.49)
	var top := Color(0.22, 0.25, 0.27)
	var c := bot.lerp(mid, clampf(ht * 2.1, 0.0, 1.0)).lerp(top, clampf((ht - 0.58) / 0.42, 0.0, 1.0))
	# Hắt xanh ngọc lên vách Khoang 3 quanh Giếng Thiêng
	if z < -17.5:
		var m := clampf((-17.5 - z) / 6.0, 0.0, 1.0)
		c = c.lerp(Color(0.32, 0.56, 0.52), m * 0.36 * (1.0 - ht * 0.5))
	return c


static func _add_flagstones_and_puddle(st_f: SurfaceTool) -> void:
	# Các phiến đá cổ lát đường từ Khoang 2 qua Cửa cổ tới Giếng Thiêng (y = 0.025 m)
	var stones := [
		Vector3(0.0, 0.02, -7.2), Vector3(-0.3, 0.02, -9.2), Vector3(0.2, 0.02, -11.0),
		Vector3(0.0, 0.02, -14.2), Vector3(0.0, 0.02, -16.5), Vector3(0.1, 0.02, -18.8),
		Vector3(-0.1, 0.02, -20.8),
	]
	for p: Vector3 in stones:
		_emit_quad(st_f,
			p + Vector3(-0.95, 0, -0.65), p + Vector3(0.95, 0, -0.65),
			p + Vector3(0.95, 0,  0.65), p + Vector3(-0.95, 0, 0.65),
			Vector2(0.1, 0.1), Vector2(0.6, 0.1), Vector2(0.6, 0.5), Vector2(0.1, 0.5),
			Color(0.70, 0.72, 0.68), Color(0.70, 0.72, 0.68), Color(0.66, 0.69, 0.65), Color(0.66, 0.69, 0.65),
			Vector3.UP)
	# Vũng nước rỉ góc Đông Khoang 1 (nằm gọn giữa hốc Đông, không vướng mép tường)
	var pc := Vector3(2.85, 0.03, 8.1)
	var pr := 1.32
	for i in 10:
		var a0 := float(i) * TAU / 10.0
		var a1 := float(i + 1) * TAU / 10.0
		_emit_tri(st_f, pc,
			pc + Vector3(cos(a0) * pr, 0, sin(a0) * pr * 0.85),
			pc + Vector3(cos(a1) * pr, 0, sin(a1) * pr * 0.85),
			Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0),
			Color(0.28, 0.62, 0.68), Color(0.20, 0.45, 0.52), Color(0.20, 0.45, 0.52), Vector3.UP)


# ==============================================================================
# 3. MESH RỄ CÂY BUÔNG VÁCH + ĐỒ ẨN CƯ KHOANG 1 + BIA PHÙ ĐIÊU KHOANG 2 (1 MESH GỘP)
# ==============================================================================

static func _build_roots_and_hideout_mesh(mat_bark: Material, mat_stone: Material, mat_props: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()

	# --- Surface 0: Rễ cổ thụ rủ từ trần/vách hang + củi đống lửa + khung giường/thùng gỗ ---
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_dark := Color(0.56, 0.46, 0.35)
	var r_moss := Color(0.52, 0.64, 0.44)

	var hanging_roots := [
		# [start, mid, end, r0, r1] — bám sát vách sau/bên để không chắn tầm nhìn camera
		[Vector3(-7.0, 7.6,  8.5), Vector3(-6.7, 3.8,  8.1), Vector3(-6.2, 0.0,  7.7), 0.24, 0.10],
		[Vector3( 6.9, 7.6,  7.2), Vector3( 6.6, 3.8,  7.4), Vector3( 6.0, 0.0,  7.6), 0.24, 0.10],
		[Vector3(-3.3, 7.4, -1.6), Vector3(-3.1, 4.0, -1.8), Vector3(-2.9, 0.0, -1.7), 0.20, 0.08],
		[Vector3( 3.3, 7.5, -2.2), Vector3( 3.1, 4.2, -2.0), Vector3( 2.9, 0.0, -1.8), 0.20, 0.08],
		[Vector3(-6.7, 7.8, -12.6), Vector3(-6.4, 4.0, -12.9), Vector3(-5.9, 0.0, -13.1), 0.24, 0.10],
		[Vector3( 6.7, 7.8, -12.6), Vector3( 6.4, 4.0, -12.9), Vector3( 5.9, 0.0, -13.1), 0.24, 0.10],
		[Vector3(-6.6, 8.0, -24.5), Vector3(-6.3, 4.0, -24.8), Vector3(-5.8, 0.0, -25.0), 0.25, 0.10],
		[Vector3( 6.6, 8.0, -24.5), Vector3( 6.3, 4.0, -24.8), Vector3( 5.8, 0.0, -25.0), 0.25, 0.10],
		[Vector3( 0.0, 8.2, -31.2), Vector3( 0.2, 4.4, -30.8), Vector3(-0.2, 0.0, -30.2), 0.28, 0.11],
	]
	for hr in hanging_roots:
		var pts := _sample_bezier_2(hr[0], hr[1], hr[2], 7, 0.22, float(hr[3]) * 100.0)
		_emit_root_tube(st_b, pts, hr[3], hr[4], 5, r_dark, r_moss)

	# Củi xếp chéo trong đống lửa Khoang 1 (-3.8, 0.14, 8.6)
	for i in 4:
		var ang := float(i) * PI * 0.25 + 0.2
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var p0 := Vector3(-3.8, 0.08, 8.6) - dir * 0.42
		var p1 := Vector3(-3.8, 0.22, 8.6) + dir * 0.36
		_emit_root_tube(st_b, [p0, p1], 0.075, 0.065, 5, Color(0.32, 0.20, 0.12), Color(0.45, 0.26, 0.14))

	# Khung giường gỗ thấp + thùng gỗ + ghế đẩu của Người giữ lễ ở hốc Tây Khoang 1
	_add_beveled_stone(st_b, Vector3(-5.35, 0.18, 7.10), Vector3(1.15, 0.36, 2.05),
		0.03, 0.98, Vector3(0.0, 0.18, 0.0), 0.01, 701.0, Color(0.34, 0.22, 0.14), Color(0.52, 0.36, 0.22), 1.08)
	_add_beveled_stone(st_b, Vector3(-4.85, 0.38, 10.15), Vector3(0.84, 0.76, 0.84),
		0.03, 0.98, Vector3(0.0, -0.25, 0.0), 0.01, 707.0, Color(0.38, 0.26, 0.16), Color(0.58, 0.42, 0.26), 1.08)
	_add_beveled_stone(st_b, Vector3(-3.25, 0.24, 7.35), Vector3(0.56, 0.48, 0.56),
		0.03, 0.94, Vector3(0.0, 0.40, 0.0), 0.01, 713.0, Color(0.40, 0.28, 0.18), Color(0.60, 0.44, 0.28), 1.08)

	st_b.generate_normals()
	st_b.generate_tangents()
	st_b.commit(mesh)
	mesh.surface_set_material(0, mat_bark)

	# --- Surface 1: Vòng đá bếp lửa Khoang 1 + Bia đá dựng Phù điêu Khoang 2 + Đá rêu trang trí ---
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Vòng 7 viên đá quanh đống lửa (-3.8, 0, 8.6)
	for i in 7:
		var a := float(i) * TAU / 7.0
		var pos := Vector3(-3.8 + cos(a) * 0.62, 0.13, 8.6 + sin(a) * 0.62)
		_add_beveled_stone(st_s, pos, Vector3(0.32, 0.26, 0.28), 0.03, 0.92,
			Vector3(0.0, a, 0.0), 0.012, 730.0 + float(i) * 7.0, Color(0.38, 0.40, 0.38), Color(0.66, 0.66, 0.62), 1.12)

	# Bia đá đựng Phù điêu gợi ý 4 giai đoạn ở Khoang 2: vị trí (-4.9, 0.0, -10.2), xoay hướng vào tâm phòng (+28° Y)
	var stele_pos := Vector3(-4.9, 0.0, -10.2)
	var stele_rot := Vector3(0.0, 0.48, 0.0)
	_add_beveled_stone(st_s, stele_pos + Vector3(0.0, 0.22, 0.0), Vector3(2.55, 0.44, 0.88),
		0.04, 0.95, stele_rot, 0.014, 761.0, Color(0.44, 0.50, 0.44), Color(0.76, 0.78, 0.72), 1.15)
	_add_beveled_stone(st_s, stele_pos + Vector3(0.0, 1.32, 0.0), Vector3(2.26, 1.82, 0.54),
		0.05, 0.94, stele_rot, 0.016, 767.0, Color(0.52, 0.56, 0.52), Color(0.86, 0.88, 0.82), 1.18)

	# 4 cột đá lùn rêu phong quanh Khoang 3 (tôn Giếng Thiêng)
	for i in 4:
		var a := (float(i) + 0.5) * TAU / 4.0
		var rp := Vector3(cos(a) * 4.4, 0.0, -24.4 + sin(a) * 4.4)
		var h := 1.45 if i % 2 == 0 else 1.85
		_add_beveled_stone(st_s, rp + Vector3(0.0, h * 0.5, 0.0), Vector3(0.64, h, 0.64),
			0.04, 0.92, Vector3(0.0, a, 0.02), 0.018, 790.0 + float(i) * 11.0,
			Color(0.40, 0.50, 0.44), Color(0.78, 0.82, 0.76), 1.16)

	st_s.generate_normals()
	st_s.generate_tangents()
	st_s.commit(mesh)
	mesh.surface_set_material(1, mat_stone)

	# --- Surface 2: Đệm vải xanh trầm trên giường + than hồng đống lửa + cuộn giấy nghi lễ ---
	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Chăn/đệm trên giường gỗ (-5.35, 0.41, 7.10)
	_add_beveled_stone(st_p, Vector3(-5.35, 0.42, 7.12), Vector3(1.02, 0.14, 1.82),
		0.03, 0.96, Vector3(0.0, 0.18, 0.0), 0.008, 811.0, Color(0.24, 0.36, 0.28), Color(0.34, 0.48, 0.38), 1.05)
	# Gối vải
	_add_beveled_stone(st_p, Vector3(-5.48, 0.52, 6.45), Vector3(0.74, 0.14, 0.38),
		0.03, 0.90, Vector3(0.0, 0.18, 0.0), 0.008, 817.0, Color(0.62, 0.56, 0.44), Color(0.78, 0.72, 0.58), 1.05)
	# Cuộn giấy da đặt trên thùng gỗ
	_add_beveled_stone(st_p, Vector3(-4.82, 0.82, 10.12), Vector3(0.46, 0.12, 0.14),
		0.02, 0.96, Vector3(0.0, 0.35, 0.0), 0.004, 823.0, Color(0.74, 0.64, 0.46), Color(0.90, 0.82, 0.64), 1.05)
	# Lõi than hồng trong đống lửa
	_add_beveled_stone(st_p, Vector3(-3.8, 0.12, 8.6), Vector3(0.56, 0.14, 0.56),
		0.04, 0.80, Vector3.ZERO, 0.015, 829.0, Color(0.95, 0.36, 0.10), Color(1.0, 0.74, 0.24), 1.25)

	st_p.generate_normals()
	st_p.commit(mesh)
	mesh.surface_set_material(2, mat_props)

	return mesh


# ==============================================================================
# 4. MESH CÁNH CỬA ĐÁ CỔ, BỆ ĐÁ GIẢI ĐỐ, GIẾNG THIÊNG & CỬA HANG BÊN THÁC
# ==============================================================================

static func _build_ancient_door_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Phiến cửa đá cổ lớn (rộng 4.4 m, cao 4.9 m, dày 0.72 m), chạm khung nổi + phù điêu vòng tròn ở giữa
	_add_beveled_stone(st, Vector3(0.0, 2.45, 0.0), Vector3(4.36, 4.90, 0.70),
		0.06, 0.99, Vector3.ZERO, 0.016, 901.0, Color(0.48, 0.54, 0.50), Color(0.84, 0.86, 0.80), 1.18)
	# 2 dải viền chạm nổi mặt trước (+Z) & mặt sau (-Z)
	for sz in [-1.0, 1.0]:
		_add_beveled_stone(st, Vector3(-1.52, 2.45, sz * 0.38), Vector3(0.42, 4.30, 0.14),
			0.025, 0.98, Vector3.ZERO, 0.008, 911.0 + sz, Color(0.56, 0.62, 0.56), Color(0.88, 0.90, 0.84), 1.20)
		_add_beveled_stone(st, Vector3( 1.52, 2.45, sz * 0.38), Vector3(0.42, 4.30, 0.14),
			0.025, 0.98, Vector3.ZERO, 0.008, 919.0 + sz, Color(0.56, 0.62, 0.56), Color(0.88, 0.90, 0.84), 1.20)
		_add_beveled_stone(st, Vector3( 0.00, 2.55, sz * 0.40), Vector3(1.36, 1.36, 0.18),
			0.04, 0.96, Vector3(0.0, 0.0, PI * 0.25), 0.010, 929.0 + sz, Color(0.54, 0.64, 0.54), Color(0.92, 0.94, 0.86), 1.22)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


static func _build_pedestal_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Đế bát giác
	_add_octagonal_slab(st, Vector3(0.0, 0.0, 0.0), 0.62, 0.56, 0.24, 0.03, 941.0,
		Color(0.44, 0.52, 0.44), Color(0.78, 0.80, 0.74))
	# Trụ thân bệ đá
	_add_beveled_stone(st, Vector3(0.0, 0.66, 0.0), Vector3(0.68, 0.86, 0.68),
		0.04, 0.93, Vector3.ZERO, 0.012, 947.0, Color(0.54, 0.58, 0.54), Color(0.86, 0.88, 0.82), 1.18)
	# Mặt mâm trên cùng
	_add_beveled_stone(st, Vector3(0.0, 1.15, 0.0), Vector3(0.84, 0.16, 0.84),
		0.03, 1.03, Vector3.ZERO, 0.008, 953.0, Color(0.62, 0.66, 0.62), Color(0.94, 0.95, 0.88), 1.20)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


static func _build_sacred_well_mesh(mat_stone: Material, mat_water: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()

	# --- Surface 0: Thành giếng đá bát giác rêu phong + bậc thềm tròn quanh giếng ---
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Thềm bậc rộng quanh giếng (r = 2.65 m, y = 0 .. 0.22 m)
	_add_octagonal_slab(st_s, Vector3(0.0, 0.0, 0.0), 2.68, 2.54, 0.22, 0.04, 961.0,
		Color(0.40, 0.52, 0.44), Color(0.78, 0.82, 0.76))
	# 8 khối thành giếng đá ghép vòng tròn quanh lòng giếng (r_mid = 1.48 m, y = 0.22 .. 1.14 m)
	for i in 8:
		var a := (float(i) + 0.5) * TAU / 8.0
		var pos := Vector3(cos(a) * 1.44, 0.68, sin(a) * 1.44)
		_add_beveled_stone(st_s, pos, Vector3(0.46, 0.94, 1.24),
			0.04, 0.96, Vector3(0.0, -a, 0.0), 0.014, 970.0 + float(i) * 7.0,
			Color(0.46, 0.56, 0.50), Color(0.88, 0.92, 0.86), 1.18)
		# Mép gờ mũ giếng
		var cap_p := Vector3(cos(a) * 1.46, 1.18, sin(a) * 1.46)
		_add_beveled_stone(st_s, cap_p, Vector3(0.56, 0.16, 1.32),
			0.028, 1.02, Vector3(0.0, -a, 0.0), 0.008, 1020.0 + float(i) * 7.0,
			Color(0.58, 0.66, 0.60), Color(0.96, 0.98, 0.92), 1.20)
	st_s.generate_normals()
	st_s.generate_tangents()
	st_s.commit(mesh)
	mesh.surface_set_material(0, mat_stone)

	# --- Surface 1: Mặt Nước Thần xanh ngọc phát sáng (vòng ngoài sâu, tâm phát quang dịu không cháy trắng) ---
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wy := 1.02
	var center := Vector3(0.0, wy, 0.0)
	var r_in := 0.56
	var r_w := 1.32
	for i in 12:
		var a0 := float(i) * TAU / 12.0
		var a1 := float(i + 1) * TAU / 12.0
		var p0_in := Vector3(cos(a0) * r_in, wy, sin(a0) * r_in)
		var p1_in := Vector3(cos(a1) * r_in, wy, sin(a1) * r_in)
		var p0_out := Vector3(cos(a0) * r_w, wy, sin(a0) * r_w)
		var p1_out := Vector3(cos(a1) * r_w, wy, sin(a1) * r_w)
		_emit_tri(st_w, center, p0_in, p1_in,
			Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.22, 0.5 + sin(a0) * 0.22),
			Vector2(0.5 + cos(a1) * 0.22, 0.5 + sin(a1) * 0.22),
			Color(0.52, 0.96, 0.84), Color(0.24, 0.80, 0.66), Color(0.24, 0.80, 0.66), Vector3.UP)
		_emit_quad(st_w, p0_in, p0_out, p1_out, p1_in,
			Vector2(0.3, 0.3), Vector2(0.8, 0.3), Vector2(0.8, 0.8), Vector2(0.3, 0.8),
			Color(0.24, 0.80, 0.66), Color(0.10, 0.46, 0.42), Color(0.10, 0.46, 0.42), Color(0.24, 0.80, 0.66), Vector3.UP)
	st_w.generate_normals()
	st_w.commit(mesh)
	mesh.surface_set_material(1, mat_water)

	return mesh


static func _build_cave_entrance_mesh(mat_stone: Material, mat_bark: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	# --- Surface 0: Vòm cửa hang đá rêu phong + mái đá bọc hậu (đặt bên khe thác trên wood.tscn) ---
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m_bot := Color(0.42, 0.50, 0.42)
	var m_top := Color(0.82, 0.82, 0.75)
	# 2 trụ đá lớn tạo miệng hang rộng ~3.2 m, cao ~3.3 m
	for sx in [-1.0, 1.0]:
		_add_beveled_stone(st, Vector3(sx * 2.10, 1.55, 0.0), Vector3(1.45, 3.20, 2.50),
			0.08, 0.90, Vector3(0.0, sx * 0.08, sx * 0.05), 0.04, 1101.0 + sx * 5.0, m_bot, m_top, 1.15)
		_add_beveled_stone(st, Vector3(sx * 2.65, 0.95, 0.72), Vector3(1.12, 1.95, 1.48),
			0.07, 0.88, Vector3(0.0, -sx * 0.24, -sx * 0.06), 0.04, 1117.0 + sx * 5.0, m_bot, m_top, 1.14)
	# Vòm đá lớn phía trên miệng hang + mũ đá rêu phủ nối mượt vào vách thác
	_add_beveled_stone(st, Vector3(0.0, 3.62, -0.25), Vector3(5.65, 1.38, 3.15),
		0.10, 0.88, Vector3(0.04, 0.0, 0.0), 0.05, 1131.0, Color(0.46, 0.54, 0.44), m_top, 1.16)
	_add_beveled_stone(st, Vector3(0.0, 4.22, -0.75), Vector3(4.20, 0.72, 2.20),
		0.08, 0.86, Vector3(0.08, 0.0, 0.0), 0.04, 1139.0, Color(0.38, 0.50, 0.36), Color(0.56, 0.66, 0.46), 1.12)
	st.generate_normals()
	st.generate_tangents()
	st.commit(mesh)
	mesh.surface_set_material(0, mat_stone)

	# --- Surface 1: Rễ cây cổ ôm viền ngoài hai bên trụ & đỉnh vòm (không cắt ngang mặt trước) ---
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		var pts := _sample_bezier_2(
			Vector3(sx * 2.75, 0.0, 1.38),
			Vector3(sx * 2.55, 2.55, 1.32),
			Vector3(sx * 1.45, 4.35, 0.85),
			7, 0.08, 1161.0 + sx * 9.0
		)
		_emit_root_tube(st_r, pts, 0.17, 0.08, 5, Color(0.54, 0.44, 0.33), Color(0.48, 0.58, 0.40))
	st_r.generate_normals()
	st_r.generate_tangents()
	st_r.commit(mesh)
	mesh.surface_set_material(1, mat_bark)

	# --- Surface 2: Màn tối sâu unshaded ngay trong miệng hầm (che 100% vách núi phía sau, tạo chiều sâu hang) ---
	var st_v := SurfaceTool.new()
	st_v.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vz := 0.32
	_emit_quad(st_v,
		Vector3(-1.58, 0.0, vz), Vector3(1.58, 0.0, vz),
		Vector3( 1.58, 3.10, vz), Vector3(-1.58, 3.10, vz),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1),
		Color(0.025, 0.03, 0.03), Color(0.025, 0.03, 0.03),
		Color(0.012, 0.016, 0.016), Color(0.012, 0.016, 0.016), Vector3(0, 0, 1))
	# Mặt sàn tối dẫn vào miệng hang (che cỏ sáng lọt sâu trong cửa hang)
	_emit_quad(st_v,
		Vector3(-1.55, 0.03, vz), Vector3(1.55, 0.03, vz),
		Vector3( 1.55, 0.03, 0.92), Vector3(-1.55, 0.03, 0.92),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1),
		Color(0.025, 0.03, 0.03), Color(0.025, 0.03, 0.03),
		Color(0.09, 0.11, 0.10), Color(0.09, 0.11, 0.10), Vector3.UP)
	st_v.generate_normals()
	st_v.commit(mesh)
	var mat_void := StandardMaterial3D.new()
	mat_void.resource_name = "RitualCave_MouthVoid"
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.vertex_color_use_as_albedo = true
	mat_void.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(2, mat_void)
	return mesh


# ==============================================================================
# 5. LẮP RÁP SCENE HANG ĐỘNG (levels/level1/ritual_keeper_cave.tscn)
# ==============================================================================

static func _assemble_cave_scene(
		floor_mesh: ArrayMesh,
		walls_mesh: ArrayMesh,
		roots_props_mesh: ArrayMesh,
		door_mesh: ArrayMesh,
		pedestal_mesh: ArrayMesh,
		well_mesh: ArrayMesh,
		floor_col_faces: PackedVector3Array,
		wall_col_faces: PackedVector3Array,
		sym_textures: Array[Texture2D],
		relief_tex: Texture2D,
		tex_sparkle: Texture2D,
		_mat_stone: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "RitualKeeperCave"

	# --- A. WorldEnvironment (fog tắt để Editor Orthogonal rõ nét, giống BeehiveInterior) ---
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.022, 0.032, 0.030)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.50)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.10
	env.fog_enabled = false
	we.environment = env
	_add(root, we, root)

	var rim := DirectionalLight3D.new()
	rim.name = "CavernRimLight"
	rim.add_to_group(&"sun")
	rim.rotation_degrees = Vector3(-56.0, 22.0, 0.0)
	rim.light_color = Color(0.84, 0.94, 0.90)
	rim.light_energy = 0.55
	rim.shadow_enabled = true
	rim.directional_shadow_max_distance = 120.0
	_add(root, rim, root)

	# --- B. Player, GameCamera, HUD (nối chuẩn theo beehive_interior.tscn) ---
	var player_ps := load(PLAYER_SCENE_PATH) as PackedScene
	var player := player_ps.instantiate()
	player.name = "Player"
	player.position = Vector3(0.0, 0.15, 13.0)
	_add(root, player, root)

	var cam_ps := load(CAMERA_SCENE_PATH) as PackedScene
	var game_cam := cam_ps.instantiate()
	game_cam.name = "GameCamera"
	_add(root, game_cam, root)
	root.set_editable_instance(game_cam, true)
	var pcam := game_cam.get_node_or_null("PlayerPCamera")
	if pcam != null:
		pcam.set(&"follow_target", player)

	var hud_ps := load(HUD_SCENE_PATH) as PackedScene
	var hud := hud_ps.instantiate()
	hud.name = "HUD"
	_add(root, hud, root)

	# --- C. Environment (chỉ các mesh gộp nhẹ!) ---
	var env_node := Node3D.new()
	env_node.name = "Environment"
	_add(root, env_node, root)

	# Nền tối sâu bên dưới để che khoảng trống dưới hang
	var void_mi := MeshInstance3D.new()
	void_mi.name = "SubterraneanVoid"
	void_mi.position = Vector3(0.0, -2.5, -5.0)
	void_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vm := PlaneMesh.new()
	vm.size = Vector2(200.0, 200.0)
	var vmat := StandardMaterial3D.new()
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.albedo_color = Color(0.018, 0.025, 0.024)
	vm.material = vmat
	void_mi.mesh = vm
	_add(env_node, void_mi, root)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "CavernFloor"
	floor_mi.mesh = floor_mesh
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(env_node, floor_mi, root)

	var walls_mi := MeshInstance3D.new()
	walls_mi.name = "CavernWalls"
	walls_mi.mesh = walls_mesh
	_add(env_node, walls_mi, root)

	var props_mi := MeshInstance3D.new()
	props_mi.name = "RootsAndHideoutProps"
	props_mi.mesh = roots_props_mesh
	_add(env_node, props_mi, root)

	# Luồng ánh sáng giếng trời rọi xuống Giếng Thiêng (Khoang 3)
	var beam_mi := _make_sunbeam_node()
	beam_mi.position = Vector3(0.0, 5.2, -24.4)
	_add(env_node, beam_mi, root)

	# --- D. Hệ thống ánh sáng phân tách cảm xúc 3 khoang ---
	var lights := Node3D.new()
	lights.name = "Lights"
	_add(root, lights, root)

	# Khoang 1: ánh thác xanh mát ở cửa hang + ánh lửa trại cam ấm bên góc Người giữ lễ
	_add_omni(lights, "EntranceWaterfallBounce", Vector3(0.0, 4.2, 17.5), Color(0.62, 0.88, 0.96), 1.8, 16.0, root)
	_add_omni(lights, "HideoutCampfireLight", Vector3(-3.8, 1.35, 8.6), Color(1.0, 0.64, 0.28), 3.1, 16.5, root)
	_add_omni(lights, "Chamber1FillLight", Vector3(2.8, 5.2, 7.2), Color(0.66, 0.82, 0.78), 1.2, 16.0, root)
	# Hành lang & Khoang 2: trầm cổ kính, nhấn vào bia phù điêu & cửa cổ
	_add_omni(lights, "CorridorLight", Vector3(0.0, 4.8, -1.2), Color(0.56, 0.74, 0.68), 1.3, 14.0, root)
	_add_omni(lights, "PuzzleHallLight", Vector3(0.0, 5.8, -10.4), Color(0.74, 0.86, 0.80), 2.1, 20.0, root)
	_add_omni(lights, "ReliefAccentLight", Vector3(-4.2, 2.3, -9.2), Color(0.86, 0.94, 0.78), 1.1, 8.0, root)
	# Khoang 3: ánh sáng xanh ngọc linh thiêng + nắng giếng trời
	_add_omni(lights, "WellChamberSkyLight", Vector3(0.0, 7.2, -24.4), Color(0.72, 1.0, 0.86), 2.8, 22.0, root)

	# Hạt tia lửa nhỏ bay trên đống lửa Khoang 1
	var fire_p := _make_particles("CampfireEmbers", Vector3(-3.8, 0.35, 8.6), tex_sparkle,
		Color(1.0, 0.66, 0.22), Color(1.0, 0.36, 0.10), 12, 0.45, 0.16)
	_add(lights, fire_p, root)

	# --- E. Câu đố Cánh cửa cổ (Khoang 2) ---
	var puzzle_root := Node3D.new()
	puzzle_root.name = "AncientDoorPuzzle"
	puzzle_root.set_script(load(PUZZLE_CTRL_SCRIPT))
	_add(root, puzzle_root, root)

	# Cánh cửa đá chặn lối vào Khoang 3 (z = -15.6)
	var door_mi := MeshInstance3D.new()
	door_mi.name = "AncientStoneDoor"
	door_mi.position = Vector3(0.0, 0.0, -15.6)
	door_mi.mesh = door_mesh
	_add(puzzle_root, door_mi, root)

	var door_blocker := StaticBody3D.new()
	door_blocker.name = "DoorBlocker"
	door_blocker.position = Vector3(0.0, 2.4, -15.6)
	door_blocker.collision_layer = 1
	door_blocker.collision_mask = 0
	_add(puzzle_root, door_blocker, root)
	_add_box_col(door_blocker, "CollisionShape3D", Vector3.ZERO, Vector3(4.5, 4.8, 0.9), root)

	var door_glow := _add_omni(puzzle_root, "DoorUnlockGlow", Vector3(0.0, 2.6, -14.6), Color(0.36, 1.0, 0.62), 0.0, 12.0, root)
	door_glow.visible = false

	# Bia phù điêu gợi ý (Sprite3D căn giữa mặt trước bia đá tại (-4.9, 1.52, -10.2), xoay +0.48 rad)
	var relief_spr := Sprite3D.new()
	relief_spr.name = "ReliefCarvingSprite"
	relief_spr.texture = relief_tex
	relief_spr.pixel_size = 0.0132
	relief_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	relief_spr.position = Vector3(-4.9, 1.50, -10.2) + Basis.from_euler(Vector3(0.0, 0.48, 0.0)) * Vector3(0.0, 0.0, 0.30)
	relief_spr.rotation = Vector3(0.0, 0.48, 0.0)
	relief_spr.shaded = false
	_add(puzzle_root, relief_spr, root)

	var relief_prompt := Marker3D.new()
	relief_prompt.name = "ReliefPromptPoint"
	relief_prompt.position = Vector3(-4.9, 2.55, -10.2)
	_add(puzzle_root, relief_prompt, root)

	var relief_inter := _make_interactable(puzzle_root, "ReliefInteractable", Vector3(-4.6, 0.5, -9.8), 1.9, "Xem bia phù điêu", relief_prompt, root)

	# 4 bệ đá giải đố xếp thành vòng cung từ trái sang phải trước cánh cửa
	var ped_coords := [
		Vector3(-3.75, 0.0, -12.4),
		Vector3(-1.25, 0.0, -13.1),
		Vector3( 1.25, 0.0, -13.1),
		Vector3( 3.75, 0.0, -12.4),
	]
	var init_syms: Array[int] = [2, 0, 3, 1]
	var ped_nodes: Array[Node3D] = []
	for i in 4:
		var init_s: int = init_syms[i]
		var ped := Node3D.new()
		ped.name = "Pedestal_%d" % i
		ped.position = ped_coords[i]
		ped.set_script(load(PEDESTAL_SCRIPT))
		_add(puzzle_root, ped, root)

		var p_mi := MeshInstance3D.new()
		p_mi.name = "PedestalMesh"
		p_mi.mesh = pedestal_mesh
		_add(ped, p_mi, root)

		var p_body := StaticBody3D.new()
		p_body.name = "Collider"
		p_body.collision_layer = 1
		p_body.collision_mask = 0
		_add(ped, p_body, root)
		_add_cyl_col(p_body, "CollisionShape3D", Vector3(0.0, 0.62, 0.0), 0.52, 1.24, root)

		var sym_spr := Sprite3D.new()
		sym_spr.name = "SymbolSprite"
		sym_spr.position = Vector3(0.0, 1.68, 0.0)
		sym_spr.texture = sym_textures[init_s]
		sym_spr.pixel_size = 0.022
		sym_spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sym_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sym_spr.shaded = false
		_add(ped, sym_spr, root)

		var p_light := _add_omni(ped, "PedestalLight", Vector3(0.0, 1.65, 0.0), Color(0.62, 0.92, 0.72), 0.45, 4.2, root)

		var p_prompt := Marker3D.new()
		p_prompt.name = "PromptPoint"
		p_prompt.position = Vector3(0.0, 2.35, 0.0)
		_add(ped, p_prompt, root)

		var p_inter := _make_interactable(ped, "Interactable", Vector3(0.0, 0.5, 0.0), 1.55, "Xoay bệ đá", p_prompt, root)

		ped.set(&"pedestal_index", i)
		ped.set(&"initial_symbol", init_s)
		ped.set(&"symbol_textures", sym_textures)
		ped.set(&"interactable", p_inter)
		ped.set(&"symbol_sprite", sym_spr)
		ped.set(&"glow_light", p_light)
		ped_nodes.append(ped)

	puzzle_root.set(&"pedestals", ped_nodes)
	puzzle_root.set(&"door_mesh", door_mi)
	puzzle_root.set(&"door_blocker", door_blocker)
	puzzle_root.set(&"relief_interactable", relief_inter)
	puzzle_root.set(&"door_glow_light", door_glow)

	# --- F. Giếng Thiêng chứa Nước Thần (Khoang 3, z = -24.4) ---
	var well := Node3D.new()
	well.name = "SacredWell"
	well.position = Vector3(0.0, 0.0, -24.4)
	well.set_script(load(WELL_SCRIPT))
	_add(root, well, root)

	var well_mi := MeshInstance3D.new()
	well_mi.name = "WellMesh"
	well_mi.mesh = well_mesh
	_add(well, well_mi, root)

	var well_body := StaticBody3D.new()
	well_body.name = "WellCollider"
	well_body.collision_layer = 1
	well_body.collision_mask = 0
	_add(well, well_body, root)
	_add_cyl_col(well_body, "WellRim", Vector3(0.0, 0.65, 0.0), 1.65, 1.30, root)

	var well_light := _add_omni(well, "WellGlowLight", Vector3(0.0, 1.75, 0.0), Color(0.28, 0.96, 0.72), 2.35, 13.5, root)
	var well_sparks := _make_particles("WellSparkles", Vector3(0.0, 1.15, 0.0), tex_sparkle,
		Color(0.68, 1.0, 0.88), Color(0.26, 0.92, 0.68), 20, 1.15, 0.22)
	_add(well, well_sparks, root)

	var well_prompt := Marker3D.new()
	well_prompt.name = "PromptPoint"
	well_prompt.position = Vector3(0.0, 2.35, 0.0)
	_add(well, well_prompt, root)

	var well_inter := _make_interactable(well, "Interactable", Vector3(0.0, 0.6, 0.0), 2.65, "Lấy Nước Thần", well_prompt, root)

	well.set(&"interactable", well_inter)
	well.set(&"well_light", well_light)
	well.set(&"sparkle_particles", well_sparks)

	# --- G. Va chạm sàn, vách hang & chặn đáy cửa ra ---
	var cols := StaticBody3D.new()
	cols.name = "Collisions"
	cols.collision_layer = 1
	cols.collision_mask = 0
	_add(root, cols, root)

	var f_shape := ConcavePolygonShape3D.new()
	f_shape.set_faces(floor_col_faces)
	var f_col := CollisionShape3D.new()
	f_col.name = "FloorCollider"
	f_col.shape = f_shape
	_add(cols, f_col, root)

	var w_shape := ConcavePolygonShape3D.new()
	w_shape.set_faces(wall_col_faces)
	var w_col := CollisionShape3D.new()
	w_col.name = "CavernWallCollider"
	w_col.shape = w_shape
	_add(cols, w_col, root)

	var south_stop := _add_box_col(cols, "SouthExitStopCollider", Vector3(0.0, 3.0, 21.6), Vector3(8.0, 6.0, 1.2), root)

	# Chặn va chạm cho đống lửa & giường/thùng góc Tây Khoang 1 + bia phù điêu Khoang 2
	_add_cyl_col(cols, "CampfireCollider", Vector3(-3.8, 0.45, 8.6), 0.72, 0.9, root)
	_add_box_col(cols, "HideoutBedCollider", Vector3(-5.35, 0.45, 7.1), Vector3(1.25, 0.9, 2.15), root)
	_add_box_col(cols, "HideoutCrateCollider", Vector3(-4.85, 0.45, 10.15), Vector3(0.95, 0.9, 0.95), root)
	var rel_col := _add_box_col(cols, "ReliefSteleCollider", Vector3(-4.9, 1.1, -10.2), Vector3(2.55, 2.2, 0.95), root)
	rel_col.rotation = Vector3(0.0, 0.48, 0.0)

	# --- H. SpawnPoints, NPCMarkers & ExitTransition ---
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	_add(root, spawns, root)

	var sp_ext := Marker3D.new()
	sp_ext.name = "FromExterior"
	sp_ext.position = Vector3(0.0, 0.15, 17.6)
	_add(spawns, sp_ext, root)

	var sp_walk := Marker3D.new()
	sp_walk.name = "WalkTarget"
	sp_walk.position = Vector3(0.0, 0.0, -4.0)
	_add(sp_ext, sp_walk, root)

	var sp_def := Marker3D.new()
	sp_def.name = "Default"
	sp_def.position = Vector3(0.0, 0.15, 13.0)
	_add(spawns, sp_def, root)

	var npc_marks := Node3D.new()
	npc_marks.name = "NPCMarkers"
	_add(root, npc_marks, root)
	var m_hide := _add_marker(npc_marks, "KeeperHideoutPoint", Vector3(-2.1, 0.05, 8.4), root)
	var m_well := _add_marker(npc_marks, "KeeperWellPoint", Vector3(-2.6, 0.05, -22.6), root)
	var m_exit := _add_marker(npc_marks, "KeeperLeaveExitPoint", Vector3(0.0, 0.05, 19.5), root)

	# NPC Người giữ lễ + Controller điều phối hành vi trong Hang động (MQ-MOC-06A → 06C)
	var keeper_ps := load("res://scenes/npc/moc/ritual_keeper.tscn") as PackedScene
	if keeper_ps != null:
		var keeper := keeper_ps.instantiate() as Node3D
		keeper.name = "RitualKeeper"
		keeper.position = m_hide.position
		_add(root, keeper, root)

		var k_ctrl := Node3D.new()
		k_ctrl.name = "RitualCaveKeeperController"
		k_ctrl.set_script(load("res://scripts/quests/moc/ritual_cave_keeper_controller.gd"))
		_add(root, k_ctrl, root)
		k_ctrl.set(&"keeper_npc", keeper)
		k_ctrl.set(&"hideout_point", m_hide)
		k_ctrl.set(&"well_point", m_well)
		k_ctrl.set(&"leave_exit_point", m_exit)
		k_ctrl.set(&"door_puzzle", puzzle_root)

	# Dấu mục tiêu minimap cho MQ-MOC-06B (câu đố cửa cổ & Giếng Thiêng)
	var qt_script := load("res://scripts/quests/quest_target.gd")
	if qt_script != null:
		var qt_puz := Marker3D.new()
		qt_puz.name = "Target_06B_Puzzle"
		qt_puz.position = Vector3(0.0, 1.5, -13.0)
		qt_puz.set_script(qt_script)
		qt_puz.set(&"quest_id", &"mq_moc_06b")
		qt_puz.set(&"objective_index", 0)
		_add(root, qt_puz, root)

		var qt_well := Marker3D.new()
		qt_well.name = "Target_06B_Well"
		qt_well.position = Vector3(0.0, 1.5, -24.4)
		qt_well.set_script(qt_script)
		qt_well.set(&"quest_id", &"mq_moc_06b")
		qt_well.set(&"objective_index", 1)
		_add(root, qt_well, root)

	var portals := Node3D.new()
	portals.name = "Portals"
	_add(root, portals, root)

	var exit_zone := Area3D.new()
	exit_zone.name = "ExitTransition"
	exit_zone.position = Vector3(0.0, 0.5, 19.8)
	exit_zone.collision_layer = 0
	exit_zone.collision_mask = 2
	exit_zone.monitorable = false
	exit_zone.set_script(load(TRANSITION_SCRIPT))
	exit_zone.set(&"target_scene_path", WOOD_SCENE_PATH)
	exit_zone.set(&"target_spawn_id", "FromRitualCave")
	exit_zone.set(&"play_transition_cutscene", true)
	exit_zone.set(&"fade_color", Color.BLACK)
	exit_zone.set(&"fade_delay", 0.30)
	exit_zone.set(&"fade_out_time", 0.45)
	exit_zone.set(&"fade_in_time", 0.45)
	exit_zone.set(&"disable_collider_on_walk", south_stop)
	_add(portals, exit_zone, root)
	_add_box_col(exit_zone, "CollisionShape3D", Vector3(0.0, 1.0, 0.0), Vector3(5.2, 2.6, 1.8), root)
	var exit_walk := _add_marker(exit_zone, "ExitWalkTarget", Vector3(0.0, 0.0, 2.8), root)
	exit_zone.set(&"walk_target", exit_walk)

	# --- I. Nhạc nền hang động ---
	var audio := Node.new()
	audio.name = "AreaAudio"
	var audio_script := load(AREA_AUDIO_SCRIPT)
	if audio_script != null:
		audio.set_script(audio_script)
		var mus := load(CAVE_MUSIC_PATH)
		if mus != null:
			audio.set(&"music", mus)
			audio.set(&"music_volume_db", -2.0)
	_add(root, audio, root)

	return root


# ==============================================================================
# 6. LẮP RÁP SCENE CỬA HANG BÊN THÁC (scenes/objects/ritual_cave/ritual_cave_entrance.tscn)
# ==============================================================================

static func _assemble_entrance_scene(entrance_mesh: ArrayMesh) -> Node3D:
	var root := Node3D.new()
	root.name = "RitualCaveEntrance"

	var mi := MeshInstance3D.new()
	mi.name = "CaveArchMesh"
	mi.mesh = entrance_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(root, mi, root)

	# Ánh sáng nhẹ hắt từ trong miệng hang giúp người chơi nhận ra lối vào bên khe suối
	_add_omni(root, "CaveMouthGlow", Vector3(0.0, 1.45, 0.35), Color(0.95, 0.68, 0.34), 1.05, 6.8, root)

	var body := StaticBody3D.new()
	body.name = "BlockerBody"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(root, body, root)
	_add_box_col(body, "LeftPillarCol", Vector3(-2.10, 1.6, 0.0), Vector3(1.5, 3.2, 2.4), root)
	_add_box_col(body, "RightPillarCol", Vector3( 2.10, 1.6, 0.0), Vector3(1.5, 3.2, 2.4), root)
	var back_stop := _add_box_col(body, "TunnelBackCol", Vector3(0.0, 1.8, -0.85), Vector3(4.2, 3.6, 0.8), root)

	# Vùng chuyển cảnh vào Hang động Người giữ lễ (đặt sát cửa hang để kích hoạt mượt trước vách núi)
	var enter_zone := Area3D.new()
	enter_zone.name = "EnterTransition"
	enter_zone.position = Vector3(0.0, 0.5, 0.15)
	enter_zone.collision_layer = 0
	enter_zone.collision_mask = 2
	enter_zone.monitorable = false
	enter_zone.set_script(load(TRANSITION_SCRIPT))
	enter_zone.set(&"target_scene_path", CAVE_SCENE_PATH)
	enter_zone.set(&"target_spawn_id", "FromExterior")
	enter_zone.set(&"required_flag", "moc.forest2.unlocked")
	enter_zone.set(&"locked_repel_timeline", "ritual_cave_locked")
	enter_zone.set(&"locked_repel_distance", 2.4)
	enter_zone.set(&"play_transition_cutscene", true)
	enter_zone.set(&"fade_color", Color.BLACK)
	enter_zone.set(&"fade_delay", 0.30)
	enter_zone.set(&"fade_out_time", 0.45)
	enter_zone.set(&"fade_in_time", 0.45)
	enter_zone.set(&"disable_collider_on_walk", back_stop)
	_add(root, enter_zone, root)
	_add_box_col(enter_zone, "CollisionShape3D", Vector3(0.0, 1.0, 0.0), Vector3(3.0, 2.4, 1.5), root)
	var enter_walk := _add_marker(enter_zone, "WalkInTarget", Vector3(0.0, 0.0, -1.6), root)
	enter_zone.set(&"walk_target", enter_walk)

	# SpawnPoints/FromRitualCave (GameManager tự tìm thấy khi bước từ trong hang ra wood.tscn!)
	var sp_root := Node3D.new()
	sp_root.name = "SpawnPoints"
	_add(root, sp_root, root)
	var sp_out := _add_marker(sp_root, "FromRitualCave", Vector3(0.0, 0.1, 1.45), root)
	_add_marker(sp_out, "WalkTarget", Vector3(0.0, 0.0, 2.55), root)

	return root


# ==============================================================================
# 7. SINH TEXTURE PIXEL-ART NHỎ (4 BIỂU TƯỢNG SINH TRƯỞNG + BIA PHÙ ĐIÊU)
# ==============================================================================

static func _build_symbol_textures() -> Array[Texture2D]:
	var names := ["seed", "sprout", "sapling", "tree"]
	var out: Array[Texture2D] = []
	for i in 4:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_draw_growth_icon(img, i, 0, 0, Color(0.55, 1.0, 0.72), Color(0.90, 1.0, 0.92), Color(0.10, 0.24, 0.16, 0.92))
		var tex := ImageTexture.create_from_image(img)
		var path := "%s/tex_sym_%s.tres" % [MESH_DIR, names[i]]
		ResourceSaver.save(tex, path)
		tex.take_over_path(path)
		var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D
		out.append(loaded if loaded != null else tex)
	return out


static func _build_relief_texture() -> Texture2D:
	# Bia phù điêu 144×44: 4 khung khắc 4 giai đoạn từ trái sang phải kèm mũi tên nhỏ giữa các khung
	var img := Image.create(156, 44, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.24, 0.28, 0.25, 0.96))
	# Viền đá khắc chìm
	for x in 156:
		for y in [0, 1, 42, 43]:
			img.set_pixel(x, y, Color(0.48, 0.54, 0.48, 1.0))
	for y in 44:
		for x in [0, 1, 154, 155]:
			img.set_pixel(x, y, Color(0.48, 0.54, 0.48, 1.0))
	for stage in 4:
		var ox := 4 + stage * 38
		_draw_growth_icon(img, stage, ox, 6, Color(0.56, 0.96, 0.68), Color(0.88, 0.98, 0.86), Color(0.14, 0.18, 0.16, 1.0))
		if stage < 3:
			# Mũi tên rõ nét "→" chỉ thứ tự từ trái sang phải
			var ax := ox + 32
			var ac := Color(0.92, 0.98, 0.82, 1.0)
			for k in 5:
				img.set_pixel(ax + k, 22, ac)
			img.set_pixel(ax + 3, 20, ac); img.set_pixel(ax + 4, 21, ac)
			img.set_pixel(ax + 3, 24, ac); img.set_pixel(ax + 4, 23, ac)
	var tex := ImageTexture.create_from_image(img)
	var path := MESH_DIR + "/tex_relief_growth.tres"
	ResourceSaver.save(tex, path)
	tex.take_over_path(path)
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D
	return loaded if loaded != null else tex


static func _draw_growth_icon(img: Image, stage: int, ox: int, oy: int, fg: Color, hi: Color, bg: Color) -> void:
	# Nền khung tròn/bát giác 32×32 tối để biểu tượng sáng bật rõ
	for y in 32:
		for x in 32:
			var dx := float(x) - 15.5
			var dy := float(y) - 15.5
			var r := sqrt(dx * dx + dy * dy)
			if r <= 14.5:
				var col := Color(fg.r * 0.55, fg.g * 0.65, fg.b * 0.55, 0.95) if r >= 13.0 else bg
				img.set_pixel(ox + x, oy + y, col)

	var dot := func(px: int, py: int, rad: float, c: Color) -> void:
		for y in range(maxi(0, py - int(ceil(rad))), mini(32, py + int(ceil(rad)) + 1)):
			for x in range(maxi(0, px - int(ceil(rad))), mini(32, px + int(ceil(rad)) + 1)):
				if Vector2(x - px, y - py).length() <= rad:
					img.set_pixel(ox + x, oy + y, c)

	var rect := func(x0: int, y0: int, w: int, h: int, c: Color) -> void:
		for y in range(maxi(0, y0), mini(32, y0 + h)):
			for x in range(maxi(0, x0), mini(32, x0 + w)):
				img.set_pixel(ox + x, oy + y, c)

	# Đường đất đáy
	rect.call(7, 24, 18, 2, Color(0.45, 0.54, 0.42, 1.0))

	if stage == 0:
		# 0: HẠT GIỐNG (hình giọt/hạt mập tròn nằm gọn trên đất)
		dot.call(16, 19, 4.5, fg)
		dot.call(16, 14, 2.8, fg)
		dot.call(16, 12, 1.6, hi)
		dot.call(15, 18, 1.8, hi)
	elif stage == 1:
		# 1: NẢY MẦM (thân nhỏ vươn lên + 2 lá mầm đối xứng)
		rect.call(15, 14, 2, 10, fg)
		dot.call(11, 13, 3.2, fg); dot.call(10, 12, 1.6, hi)
		dot.call(20, 13, 3.2, fg); dot.call(21, 12, 1.6, hi)
	elif stage == 2:
		# 2: CÂY NON (thân cao hơn + 4 lá xòe 2 tầng)
		rect.call(15, 9, 2, 15, fg)
		dot.call(11, 16, 2.8, fg); dot.call(20, 16, 2.8, fg)
		dot.call(11, 10, 3.2, fg); dot.call(20, 10, 3.2, fg)
		dot.call(16, 7, 2.6, hi)
	else:
		# 3: CÂY TRƯỞNG THÀNH (thân to có rễ + tán cổ thụ xum xuê)
		rect.call(14, 15, 4, 9, Color(0.76, 0.62, 0.42, 1.0))
		rect.call(11, 22, 10, 2, Color(0.76, 0.62, 0.42, 1.0))
		dot.call(16, 11, 5.5, fg)
		dot.call(10, 13, 4.0, fg)
		dot.call(22, 13, 4.0, fg)
		dot.call(16, 8, 3.6, hi)


# ==============================================================================
# 8. VẬT LIỆU & TIỆN ÍCH HÌNH HỌC
# ==============================================================================

static func _make_floor_material(albedo_tex: Texture2D, normal_tex: Texture2D, orm_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_Floor"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.08, 1.10, 1.08, 1.0)
	mat.albedo_texture = albedo_tex
	mat.metallic = 0.0
	mat.metallic_specular = 0.08
	mat.roughness = 0.94
	if orm_tex != null:
		mat.roughness_texture = orm_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.ao_enabled = true
		mat.ao_texture = orm_tex
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.28
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.15
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_wall_material(shader: Shader, albedo_tex: Texture2D) -> Material:
	if shader == null:
		return _make_floor_material(albedo_tex, null, null)
	var mat := ShaderMaterial.new()
	mat.resource_name = "RitualCave_SeeThroughWalls"
	mat.shader = shader
	mat.set_shader_parameter(&"albedo_texture", albedo_tex)
	mat.set_shader_parameter(&"albedo_color", Color(1.05, 1.08, 1.06, 1.0))
	mat.set_shader_parameter(&"use_vertex_color", true)
	mat.set_shader_parameter(&"roughness_val", 0.94)
	mat.set_shader_parameter(&"enable_see_through", true)
	mat.set_shader_parameter(&"fade_opacity", 0.10)
	mat.set_shader_parameter(&"cutout_radius", 8.8)
	mat.set_shader_parameter(&"view_slope", 1.732)
	return mat


static func _make_carved_stone_material(albedo_tex: Texture2D, normal_tex: Texture2D, orm_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_CarvedStone"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.24, 1.24, 1.18, 1.0)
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
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.25
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_bark_material(albedo_tex: Texture2D, normal_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_Bark"
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.42, 1.32, 1.18, 1.0)
	mat.albedo_texture = albedo_tex
	mat.metallic = 0.0
	mat.metallic_specular = 0.08
	mat.roughness = 0.94
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func _make_matte_props_material(normal_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_Props"
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.0
	mat.metallic_specular = 0.10
	mat.roughness = 0.90
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.4
	return mat


static func _make_sacred_water_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_SacredWater"
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.24, 0.88, 0.70, 0.94)
	mat.metallic = 0.05
	mat.metallic_specular = 0.55
	mat.roughness = 0.18
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.78, 0.58, 1.0)
	mat.emission_energy_multiplier = 0.68
	return mat


static func _make_sunbeam_node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "SkylightSunbeam"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 3.15
	cyl.height = 10.6
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.45, 0.95, 0.76, 0.09)
	cyl.material = mat
	mi.mesh = cyl
	return mi


static func _make_particles(
		node_name: String, pos: Vector3, tex: Texture2D,
		col_a: Color, col_b: Color, amount: int, radius: float, qsize: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = amount
	p.lifetime = 2.0
	p.preprocess = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.lifetime_randomness = 0.4
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.25
	pm.emission_ring_radius = radius
	pm.emission_ring_inner_radius = radius * 0.2
	pm.direction = Vector3.UP
	pm.spread = 22.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.70
	pm.gravity = Vector3(0.0, 0.08, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(col_a.r, col_a.g, col_a.b, 0.0),
		Color(col_a.r, col_a.g, col_a.b, 0.95),
		Color(col_b.r, col_b.g, col_b.b, 0.75),
		Color(col_b.r, col_b.g, col_b.b, 0.0),
	])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	if tex != null:
		mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	var q := QuadMesh.new()
	q.size = Vector2(qsize, qsize)
	q.material = mat
	p.draw_pass_1 = q
	return p


static func _make_interactable(parent: Node, node_name: String, pos: Vector3, radius: float, prompt: String, prompt_marker: Node3D, owner_root: Node) -> Area3D:
	var inter := Area3D.new()
	inter.name = node_name
	inter.position = pos
	inter.collision_layer = 64
	inter.collision_mask = 0
	inter.set_script(load(INTERACTABLE_SCRIPT))
	inter.set(&"prompt_text", prompt)
	inter.set(&"prompt_marker", prompt_marker)
	_add(parent, inter, owner_root)
	_add_cyl_col(inter, "CollisionShape3D", Vector3(0.0, 0.8, 0.0), radius, 2.0, owner_root)
	return inter


static func _add_omni(parent: Node, node_name: String, pos: Vector3, col: Color, energy: float, rng: float, owner_root: Node) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.25
	l.shadow_enabled = false
	_add(parent, l, owner_root)
	return l


static func _add_marker(parent: Node, node_name: String, pos: Vector3, owner_root: Node) -> Marker3D:
	var m := Marker3D.new()
	m.name = node_name
	m.position = pos
	_add(parent, m, owner_root)
	return m


static func _append_col_box(faces: PackedVector3Array, c: Vector3, s: Vector3) -> void:
	var hx := s.x * 0.5; var hy := s.y * 0.5; var hz := s.z * 0.5
	var p := [
		c + Vector3(-hx, -hy, -hz), c + Vector3( hx, -hy, -hz),
		c + Vector3( hx,  hy, -hz), c + Vector3(-hx,  hy, -hz),
		c + Vector3(-hx, -hy,  hz), c + Vector3( hx, -hy,  hz),
		c + Vector3( hx,  hy,  hz), c + Vector3(-hx,  hy,  hz),
	]
	var quads := [[0,1,2,3], [5,4,7,6], [4,0,3,7], [1,5,6,2]]
	for q in quads:
		faces.append(p[q[0]]); faces.append(p[q[1]]); faces.append(p[q[2]])
		faces.append(p[q[0]]); faces.append(p[q[2]]); faces.append(p[q[3]])


static func _add_octagonal_slab(st: SurfaceTool, base_center: Vector3, r_bot: float, r_top: float, height: float, bevel: float, seed_val: float, col_bot: Color, col_top: Color) -> void:
	var n := 8
	var y0 := base_center.y; var y1 := base_center.y + height - bevel; var y2 := base_center.y + height
	var r_in := r_top - bevel
	var r0: Array[Vector3] = []; var r1: Array[Vector3] = []; var r2: Array[Vector3] = []
	for i in n:
		var ang := (float(i) + 0.5) * TAU / float(n)
		var j := _hash(float(i), seed_val, 1.7, 3.3) * 0.02
		r0.append(Vector3(base_center.x + cos(ang) * (r_bot + j), y0, base_center.z + sin(ang) * (r_bot + j)))
		r1.append(Vector3(base_center.x + cos(ang) * (r_top + j), y1, base_center.z + sin(ang) * (r_top + j)))
		r2.append(Vector3(base_center.x + cos(ang) * (r_in + j * 0.5), y2, base_center.z + sin(ang) * (r_in + j * 0.5)))
	var uv_s := func(u_f: float, v_f: float) -> Vector2:
		return Vector2(0.06 + clampf(u_f, 0.0, 1.0) * 0.36, 0.368 + clampf(v_f, 0.0, 1.0) * 0.110)
	var tc := Vector3(base_center.x, y2, base_center.z)
	for i in n:
		var j := (i + 1) % n
		var od := ((r0[i] + r0[j]) * 0.5 - Vector3(base_center.x, y0, base_center.z)).normalized()
		_emit_quad(st, r0[i], r0[j], r1[j], r1[i], uv_s.call(0, 1), uv_s.call(1, 1), uv_s.call(1, 0.15), uv_s.call(0, 0.15), col_bot, col_bot, col_top, col_top, od)
		_emit_quad(st, r1[i], r1[j], r2[j], r2[i], uv_s.call(0, 0.25), uv_s.call(1, 0.25), uv_s.call(1, 0.05), uv_s.call(0, 0.05), col_top, col_top, col_top, col_top, (od + Vector3.UP).normalized())
		_emit_tri(st, tc, r2[i], r2[j], uv_s.call(0.5, 0.5), uv_s.call(0, 0), uv_s.call(1, 0), col_top, col_top, col_top, Vector3.UP)


static func _add_beveled_stone(st: SurfaceTool, center: Vector3, size: Vector3, bevel: float, top_taper: float, rot_rad: Vector3, wobble: float, seed_val: float, col_bot: Color, col_top: Color, edge_boost: float) -> void:
	var hx := size.x * 0.5; var hy := size.y * 0.5; var hz := size.z * 0.5
	var b := minf(bevel, minf(hx, minf(hy, hz)) * 0.34)
	var basis := Basis.from_euler(rot_rad)
	var use_r := _hash(seed_val, 1.0, 2.0, 3.0) > 0.0
	var u_min := 0.55 if use_r else 0.05
	var u_span := 0.36; var v_min := 0.365; var v_span := 0.115
	var verts: Dictionary = {}
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var tap := top_taper if iy > 0 else 1.0
				var jx := _hash(float(ix), float(iy), float(iz), seed_val + 1.1) * wobble
				var jy := _hash(float(ix), float(iy), float(iz), seed_val + 3.7) * wobble * 0.65
				var jz := _hash(float(ix), float(iy), float(iz), seed_val + 7.3) * wobble
				verts[_vkey(ix, iy, iz, 0)] = center + basis * Vector3(float(ix) * hx * tap + jx, float(iy) * (hy - b) + jy, float(iz) * (hz - b) * tap + jz)
				verts[_vkey(ix, iy, iz, 1)] = center + basis * Vector3(float(ix) * (hx - b) * tap + jx, float(iy) * hy + jy, float(iz) * (hz - b) * tap + jz)
				verts[_vkey(ix, iy, iz, 2)] = center + basis * Vector3(float(ix) * (hx - b) * tap + jx, float(iy) * (hy - b) + jy, float(iz) * hz * tap + jz)
	var uv_box := func(u_f: float, v_f: float) -> Vector2:
		return Vector2(u_min + clampf(u_f, 0.0, 1.0) * u_span, v_min + clampf(v_f, 0.0, 1.0) * v_span)
	var vcol := func(iy: int, boost: float) -> Color:
		var c := col_top if iy > 0 else col_bot
		return Color(minf(1.25, c.r * boost), minf(1.25, c.g * boost), minf(1.25, c.b * boost), 1.0)
	for ix in [-1, 1]:
		var d := (basis * Vector3(float(ix), 0, 0)).normalized()
		_emit_quad(st, verts[_vkey(ix, -1, -1, 0)], verts[_vkey(ix, 1, -1, 0)], verts[_vkey(ix, 1, 1, 0)], verts[_vkey(ix, -1, 1, 0)],
			uv_box.call(0, 1), uv_box.call(0, 0), uv_box.call(1, 0), uv_box.call(1, 1), vcol.call(-1, 1.0), vcol.call(1, 1.0), vcol.call(1, 1.0), vcol.call(-1, 1.0), d)
	for iy in [-1, 1]:
		var d := (basis * Vector3(0, float(iy), 0)).normalized()
		var c: Color = vcol.call(iy, 1.06 if iy > 0 else 0.72)
		_emit_quad(st, verts[_vkey(-1, iy, -1, 1)], verts[_vkey(-1, iy, 1, 1)], verts[_vkey(1, iy, 1, 1)], verts[_vkey(1, iy, -1, 1)],
			uv_box.call(0, 0), uv_box.call(0, 1), uv_box.call(1, 1), uv_box.call(1, 0), c, c, c, c, d)
	for iz in [-1, 1]:
		var d := (basis * Vector3(0, 0, float(iz))).normalized()
		_emit_quad(st, verts[_vkey(-1, -1, iz, 2)], verts[_vkey(1, -1, iz, 2)], verts[_vkey(1, 1, iz, 2)], verts[_vkey(-1, 1, iz, 2)],
			uv_box.call(0, 1), uv_box.call(1, 1), uv_box.call(1, 0), uv_box.call(0, 0), vcol.call(-1, 1.0), vcol.call(-1, 1.0), vcol.call(1, 1.0), vcol.call(1, 1.0), d)
	for iy in [-1, 1]:
		for iz in [-1, 1]:
			var d := (basis * Vector3(0, float(iy), float(iz))).normalized()
			var c: Color = vcol.call(iy, edge_boost if iy > 0 else 0.88)
			_emit_quad(st, verts[_vkey(-1, iy, iz, 1)], verts[_vkey(1, iy, iz, 1)], verts[_vkey(1, iy, iz, 2)], verts[_vkey(-1, iy, iz, 2)],
				uv_box.call(0.05, 0.12), uv_box.call(0.95, 0.12), uv_box.call(0.95, 0.24), uv_box.call(0.05, 0.24), c, c, c, c, d)
	for ix in [-1, 1]:
		for iz in [-1, 1]:
			var d := (basis * Vector3(float(ix), 0, float(iz))).normalized()
			_emit_quad(st, verts[_vkey(ix, -1, iz, 0)], verts[_vkey(ix, 1, iz, 0)], verts[_vkey(ix, 1, iz, 2)], verts[_vkey(ix, -1, iz, 2)],
				uv_box.call(0.15, 0.90), uv_box.call(0.15, 0.10), uv_box.call(0.28, 0.10), uv_box.call(0.28, 0.90),
				vcol.call(-1, edge_boost * 0.94), vcol.call(1, edge_boost), vcol.call(1, edge_boost), vcol.call(-1, edge_boost * 0.94), d)
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			var d := (basis * Vector3(float(ix), float(iy), 0)).normalized()
			var c: Color = vcol.call(iy, edge_boost if iy > 0 else 0.88)
			_emit_quad(st, verts[_vkey(ix, iy, -1, 0)], verts[_vkey(ix, iy, 1, 0)], verts[_vkey(ix, iy, 1, 1)], verts[_vkey(ix, iy, -1, 1)],
				uv_box.call(0.05, 0.72), uv_box.call(0.95, 0.72), uv_box.call(0.95, 0.84), uv_box.call(0.05, 0.84), c, c, c, c, d)
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var d := (basis * Vector3(float(ix), float(iy), float(iz))).normalized()
				var c: Color = vcol.call(iy, edge_boost if iy > 0 else 0.86)
				_emit_tri(st, verts[_vkey(ix, iy, iz, 0)], verts[_vkey(ix, iy, iz, 1)], verts[_vkey(ix, iy, iz, 2)],
					uv_box.call(0.45, 0.45), uv_box.call(0.55, 0.45), uv_box.call(0.50, 0.55), c, c, c, d)


static func _sample_bezier_2(p0: Vector3, p1: Vector3, p2: Vector3, steps: int, wobble: float, seed: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var p := omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2
		var env := sin(t * PI)
		p.x += sin(t * TAU * 1.4 + seed) * wobble * env
		p.z += cos(t * TAU * 1.5 + seed * 1.7) * wobble * env
		pts.append(p)
	return pts


static func _emit_root_tube(st: SurfaceTool, pts: Array[Vector3], r0: float, r1: float, segs: int, col_s: Color, col_e: Color) -> void:
	if pts.size() < 2: return
	var rings: Array = []; var lens: Array[float] = [0.0]; var cum := 0.0
	for i in range(1, pts.size()):
		cum += pts[i].distance_to(pts[i - 1])
		lens.append(cum)
	var prev_r := Vector3.ZERO
	for i in range(pts.size()):
		var p := pts[i]
		var tang := (pts[1] - p).normalized() if i == 0 else ((p - pts[i - 1]).normalized() if i == pts.size() - 1 else (pts[i + 1] - pts[i - 1]).normalized())
		var right: Vector3
		if prev_r.length_squared() > 0.01 and absf(prev_r.dot(tang)) < 0.95:
			right = (prev_r - tang * prev_r.dot(tang)).normalized()
		else:
			right = tang.cross(Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT).normalized()
		prev_r = right
		var up := right.cross(tang).normalized()
		var t := float(i) / float(pts.size() - 1)
		var rad := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for s in segs:
			var ang := float(s) / float(segs) * TAU + t * 1.1
			ring.append(p + (right * cos(ang) + up * sin(ang)) * rad)
		rings.append(ring)
	for i in range(pts.size() - 1):
		var ra: Array = rings[i]; var rb: Array = rings[i + 1]
		var ca := col_s.lerp(col_e, float(i) / float(pts.size() - 1))
		var cb := col_s.lerp(col_e, float(i + 1) / float(pts.size() - 1))
		var va: float = lens[i] * 0.5; var vb: float = lens[i + 1] * 0.5
		for s in segs:
			var sn := (s + 1) % segs
			var p00: Vector3 = ra[s]; var p10: Vector3 = ra[sn]; var p01: Vector3 = rb[s]; var p11: Vector3 = rb[sn]
			var od := ((p00 + p10 + p01 + p11) * 0.25 - (pts[i] + pts[i + 1]) * 0.5).normalized()
			_emit_quad(st, p00, p10, p11, p01,
				Vector2(float(s) / segs, va), Vector2(float(s + 1) / segs, va),
				Vector2(float(s + 1) / segs, vb), Vector2(float(s) / segs, vb), ca, ca, cb, cb, od)


static func _vkey(ix: int, iy: int, iz: int, axis: int) -> int:
	return ((ix + 1) * 9 + (iy + 1) * 3 + (iz + 1)) * 4 + axis


static func _hash(x: float, y: float, z: float, s: float) -> float:
	var n: float = sin(x * 127.1 + y * 311.7 + z * 74.7 + s * 19.19) * 43758.5453
	return (n - floorf(n)) * 2.0 - 1.0


static func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, c0: Color, c1: Color, c2: Color, c3: Color, out_dir: Vector3) -> void:
	_emit_tri(st, p0, p1, p2, uv0, uv1, uv2, c0, c1, c2, out_dir)
	_emit_tri(st, p0, p2, p3, uv0, uv2, uv3, c0, c2, c3, out_dir)


static func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, c0: Color, c1: Color, c2: Color, out_dir: Vector3) -> void:
	var a := p0; var b := p1; var c := p2
	var ua := uv0; var ub := uv1; var uc := uv2
	var ca := c0; var cb := c1; var cc := c2
	if (c - a).cross(b - a).dot(out_dir) < 0.0:
		var tp := b; b = c; c = tp
		var tu := ub; ub = uc; uc = tu
		var tc := cb; cb = cc; cc = tc
	st.set_smooth_group(-1); st.set_color(ca); st.set_uv(ua); st.add_vertex(a)
	st.set_smooth_group(-1); st.set_color(cb); st.set_uv(ub); st.add_vertex(b)
	st.set_smooth_group(-1); st.set_color(cc); st.set_uv(uc); st.add_vertex(c)


static func _add_box_col(parent: Node, node_name: String, pos: Vector3, size: Vector3, owner_root: Node) -> CollisionShape3D:
	var sh := BoxShape3D.new(); sh.size = size
	var col := CollisionShape3D.new(); col.name = node_name; col.shape = sh; col.position = pos
	_add(parent, col, owner_root)
	return col


static func _add_cyl_col(parent: Node, node_name: String, pos: Vector3, radius: float, height: float, owner_root: Node) -> CollisionShape3D:
	var sh := CylinderShape3D.new(); sh.radius = radius; sh.height = height
	var col := CollisionShape3D.new(); col.name = node_name; col.shape = sh; col.position = pos
	_add(parent, col, owner_root)
	return col


static func _add(parent: Node, child: Node, owner_root: Node) -> void:
	parent.add_child(child)
	child.owner = owner_root


static func _save_mesh(mesh: ArrayMesh, path: String) -> ArrayMesh:
	assert(ResourceSaver.save(mesh, path) == OK, "Lưu mesh thất bại: " + path)
	mesh.take_over_path(path)
	var reloaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as ArrayMesh
	return reloaded if reloaded != null else mesh


static func _count_tris(mesh: ArrayMesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total
