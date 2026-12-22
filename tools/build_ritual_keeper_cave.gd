@tool
extends EditorScript

## Dựng trọn bộ Scene Hang động Người giữ lễ (tuyến tính 3 khoang ~48 m) + Cửa hang bên thác nước:
##   - res://levels/level1/ritual_keeper_cave.tscn                (Scene hang 3 khoang hoàn chỉnh: Ẩn cư → Câu đố cửa cổ → Giếng Thiêng)
##   - res://scenes/objects/ritual_cave/ritual_cave_entrance.tscn (Cửa hang đá đặt bên khe suối cạnh thác trên wood.tscn)
##   - res://assets/meshes/ritual_cave/*.tres                     (mesh gộp: địa hình chia khúc, rễ/đồ ẩn cư, dây leo & nấm phát sáng, cửa, khung tranh, giếng)
##
## Hình ảnh "hang của Mộc Hươu": vách đá xám xanh liền khối phủ rêu, dây leo xanh ngọc phát sáng, rễ xoắn,
## nấm/tinh thể phát sáng, đom đóm & bào tử. Câu đố cửa cổ = ghép tranh trượt Mộc Hươu (tranh gốc bên trái, chỗ giải bên phải).
## Bố cục SDF 3 khoang, mọi marker và collider sàn/vách (lưới 1.25 m) giữ nguyên như bản trước.
##
## Chạy lại trong Godot Editor: mở file trong Script Editor → File → Run (Ctrl + Shift + X).

const MESH_DIR := "res://assets/meshes/ritual_cave"
const ENTRANCE_DIR := "res://scenes/objects/ritual_cave"
const CAVE_SCENE_PATH := "res://levels/level1/ritual_keeper_cave.tscn"
const ENTRANCE_SCENE_PATH := "res://scenes/objects/ritual_cave/ritual_cave_entrance.tscn"
const OUTSIDE_SCENE_PATH := "res://levels/level1/moc_linh_forest.tscn"

const TEX_PLASTER_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_BaseColor.png"
const TEX_PLASTER_NORMAL := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_Normal.png"
const TEX_PLASTER_ORM := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Plaster_ORM.png"
const TEX_ROCK_ALBEDO := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png"
const TEX_CAVE_ROCK_ALBEDO := "res://assets/nature_pack/Rocks_Diffuse.png"
const TEX_BARK_ALBEDO := "res://assets/nature_pack/Bark_TwistedTree.png"
const TEX_BARK_NORMAL := "res://assets/nature_pack/Bark_TwistedTree_Normal.png"
const TEX_SPARKLE_PATH := "res://assets/meshes/checkpoint/tex_checkpoint_sparkle.tres"

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const CAMERA_SCENE_PATH := "res://scenes/camera/game_camera.tscn"
const HUD_SCENE_PATH := "res://ui/scenes/hud/hud.tscn"
const TRANSITION_SCRIPT := "res://scripts/area/area_transition_zone.gd"
const INTERACTABLE_SCRIPT := "res://scripts/area/interactable.gd"
const PUZZLE_CTRL_SCRIPT := "res://scripts/objects/ritual_cave/cave_door_puzzle_controller.gd"
const WELL_SCRIPT := "res://scripts/objects/ritual_cave/sacred_well.gd"
const AREA_AUDIO_SCRIPT := "res://scripts/audio/area_audio.gd"
const CAVE_MUSIC_PATH := "res://assets/audio/Dfrank - A mysterious pass.wav"
const PCAM_SCRIPT := "res://addons/phantom_camera/scripts/phantom_camera/phantom_camera_3d.gd"
const PCAM_TWEEN_SCRIPT := "res://addons/phantom_camera/scripts/resources/tween_resource.gd"
const PCAM_CAM3D_SCRIPT := "res://addons/phantom_camera/scripts/resources/camera_3d_resource.gd"
const PICTURE_TEX_PATH := "res://assets/sprites/ritual_cave/moc_huou_picture.png"
const TILE_SHADER_PATH := "res://assets/shaders/world/picture_slide_tiles.gdshader"
const CAVE_ROCK_SHADER_PATH := "res://assets/shaders/world/cave_rock_see_through.gdshader"
const GLOW_SHADER_PATH := "res://assets/shaders/world/cave_glow_vine.gdshader"
const LIGHT_SHAFT_SHADER_PATH := "res://assets/shaders/world/cave_light_shaft.gdshader"

const GRID_X_MIN := -14.0
const GRID_X_MAX := 14.0
const GRID_Z_MIN := -36.0
const GRID_Z_MAX := 25.0
const STEP := 1.25
const WALL_H := 8.6
const WALL_BAND := 3.6

# Địa hình hiển thị (tấm liền, lưới mịn, phủ kín vùng camera nhìn thấy). Collider vẫn dùng lưới GRID_*/STEP ở trên.
const TERRAIN_STEP := 0.5
const T_X_MIN := -22.0
const T_X_MAX := 22.0
const T_Z_MIN := -41.0
const T_Z_MAX := 31.0
const WALL_TOP := 4.4
const WALL_RISE := 2.6
const DOOR_WALL_TOP := 6.2
const DOOR_WALL_RISE := 1.0
## Mốc z chia khúc mesh địa hình (mỗi khúc chỉ nhận đèn gần nó — GL Compatibility giới hạn 8 đèn/object).
const CHUNK_Z_EDGES: Array[float] = [31.0, 3.5, -5.0, -17.2, -41.0]
## Sàn cửa hang mờ dần vào bóng tối trong khoảng z này.
const ENTRANCE_FADE_Z := Vector2(22.5, 30.0)
## Hai bức tranh hai bên cánh cửa cổ (x = ∓FRAME_X), tâm tranh cao FRAME_Y.
const FRAME_X := 4.1
const FRAME_Y := 1.75
const PICTURE_SIZE := Vector2(1.1, 1.134)


## rebuild_entrance = false: giữ nguyên cửa hang bên thác (scene + mesh đã có), chỉ dựng lại trong hang.
func _run() -> void:
	run_build()


static func run_build(rebuild_entrance: bool = false) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENTRANCE_DIR))

	var tex_plaster := load(TEX_PLASTER_ALBEDO) as Texture2D
	var tex_plaster_n := load(TEX_PLASTER_NORMAL) as Texture2D
	var tex_plaster_orm := load(TEX_PLASTER_ORM) as Texture2D
	var tex_rock := load(TEX_ROCK_ALBEDO) as Texture2D
	var tex_bark := load(TEX_BARK_ALBEDO) as Texture2D
	var tex_cave_rock := load(TEX_CAVE_ROCK_ALBEDO) as Texture2D
	var tex_bark_n := load(TEX_BARK_NORMAL) as Texture2D
	var tex_sparkle := load(TEX_SPARKLE_PATH) as Texture2D
	var rock_shader := load(CAVE_ROCK_SHADER_PATH) as Shader
	var glow_shader := load(GLOW_SHADER_PATH) as Shader
	var picture_tex := load(PICTURE_TEX_PATH) as Texture2D
	var tile_shader := load(TILE_SHADER_PATH) as Shader
	var shaft_shader := load(LIGHT_SHAFT_SHADER_PATH) as Shader

	assert(tex_plaster != null and tex_rock != null and tex_bark != null and tex_cave_rock != null, "Thiếu texture nền đá/vỏ cây!")
	assert(rock_shader != null and glow_shader != null, "Thiếu shader vách đá / phát sáng của hang!")
	assert(picture_tex != null and tile_shader != null, "Thiếu ảnh tranh Mộc Hươu / shader mặt tranh!")
	assert(shaft_shader != null, "Thiếu shader cột sáng giếng trời!")

	# 1. Vật liệu (tái sử dụng texture đá/gỗ có sẵn)
	var mat_floor := _make_floor_material(tex_plaster, tex_plaster_n, tex_plaster_orm)
	var mat_walls := _make_wall_material(rock_shader, tex_cave_rock)
	var mat_glow := _make_glow_material(glow_shader)
	var mat_stone := _make_carved_stone_material(tex_rock, tex_plaster_n, tex_plaster_orm)
	var mat_bark := _make_bark_material(tex_bark, tex_bark_n)
	var mat_props := _make_matte_props_material(tex_plaster_n)
	var mat_water := _make_sacred_water_material()
	var mat_puddle := _make_puddle_material()

	# 2. Địa hình hiển thị (chia khúc) + collider (giữ nguyên thuật toán cũ)
	var grid := _terrain_grid()
	var collision := _build_cave_collision_faces()
	var chunks := _build_cave_terrain_chunks(grid, mat_floor, mat_walls, mat_puddle)
	for i in chunks.size():
		chunks[i]["floor_mesh"] = _save_mesh(chunks[i]["floor_mesh"], MESH_DIR + "/cave_floor_%d.tres" % i)
		chunks[i]["walls_mesh"] = _save_mesh(chunks[i]["walls_mesh"], MESH_DIR + "/cave_walls_%d.tres" % i)

	var roots_props_mesh := _save_mesh(_build_roots_and_hideout_mesh(grid, mat_bark, mat_stone, mat_props), MESH_DIR + "/cave_roots_and_props.tres")
	var glow_mesh := _save_mesh(_build_glow_flora_mesh(grid, mat_glow), MESH_DIR + "/cave_glow_flora.tres")
	var door_mesh := _save_mesh(_build_ancient_door_mesh(mat_stone), MESH_DIR + "/cave_ancient_door.tres")
	var frame_mesh := _save_mesh(_build_picture_frame_mesh(mat_stone), MESH_DIR + "/cave_picture_frame.tres")
	var well_mesh := _save_mesh(_build_sacred_well_mesh(mat_stone, mat_water), MESH_DIR + "/cave_sacred_well.tres")
	var build_entrance := rebuild_entrance or not ResourceLoader.exists(ENTRANCE_SCENE_PATH)
	var entrance_mesh: ArrayMesh = null
	if build_entrance:
		entrance_mesh = _save_mesh(_build_cave_entrance_mesh(mat_stone, mat_bark), MESH_DIR + "/cave_entrance_arch.tres")

	# 3. Lắp ráp Scene Hang động Người giữ lễ
	var cave_root := _assemble_cave_scene(
		chunks, roots_props_mesh, glow_mesh, door_mesh, frame_mesh, well_mesh,
		collision.floor_col_faces, collision.wall_col_faces,
		tex_sparkle, picture_tex, tile_shader, shaft_shader
	)
	var cave_packed := PackedScene.new()
	assert(cave_packed.pack(cave_root) == OK, "pack() cave thất bại")
	assert(ResourceSaver.save(cave_packed, CAVE_SCENE_PATH) == OK, "save() cave thất bại")
	cave_root.free()

	# 4. Lắp ráp Scene Cửa hang bên thác nước (đặt lên wood.tscn) — chỉ khi chưa có hoặc được yêu cầu
	if build_entrance:
		var ent_root := _assemble_entrance_scene(entrance_mesh)
		var ent_packed := PackedScene.new()
		assert(ent_packed.pack(ent_root) == OK, "pack() entrance thất bại")
		assert(ResourceSaver.save(ent_packed, ENTRANCE_SCENE_PATH) == OK, "save() entrance thất bại")
		ent_root.free()

	var floor_tris := 0
	var wall_tris := 0
	for c in chunks:
		floor_tris += _count_tris(c["floor_mesh"])
		wall_tris += _count_tris(c["walls_mesh"])
	var total_tris := floor_tris + wall_tris + _count_tris(roots_props_mesh) + _count_tris(glow_mesh) \
		+ _count_tris(door_mesh) + _count_tris(frame_mesh) * 2 + _count_tris(well_mesh)
	print("RitualCave: đã dựng %s%s | tris: floor=%d, walls=%d, props=%d, glow=%d, door=%d, frame=%d×2, well=%d (tổng=%d)" % [
		CAVE_SCENE_PATH, (" & " + ENTRANCE_SCENE_PATH) if build_entrance else " (giữ nguyên cửa hang bên thác)",
		floor_tris, wall_tris,
		_count_tris(roots_props_mesh), _count_tris(glow_mesh), _count_tris(door_mesh), _count_tris(frame_mesh),
		_count_tris(well_mesh), total_tris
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
# 2. ĐỊA HÌNH HANG: COLLIDER (LƯỚI 1.25 m, GIỮ NGUYÊN) + MESH HIỂN THỊ (LƯỚI 0.5 m, CHIA KHÚC)
# ==============================================================================

## Collider sàn & vách: giữ nguyên thuật toán của bản dựng trước (cùng lưới GRID_*/STEP, cùng ngưỡng)
## để đường đi, chỗ đứng NPC và mọi marker không đổi khi chỉ làm lại phần hình ảnh.
static func _build_cave_collision_faces() -> Dictionary:
	var nx := int(round((GRID_X_MAX - GRID_X_MIN) / STEP))
	var nz := int(round((GRID_Z_MAX - GRID_Z_MIN) / STEP))

	var sdf: Array[float] = []
	sdf.resize((nx + 1) * (nz + 1))
	for iz in range(nz + 1):
		var z := GRID_Z_MIN + float(iz) * STEP
		for ix in range(nx + 1):
			var x := GRID_X_MIN + float(ix) * STEP
			sdf[iz * (nx + 1) + ix] = _eval_cave_sdf(x, z)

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

			if d_min > WALL_BAND + 0.6:
				continue

			if d_min <= 0.45:
				var fp00 := Vector3(x0, 0.0, z0)
				var fp10 := Vector3(x1, 0.0, z0)
				var fp11 := Vector3(x1, 0.0, z1)
				var fp01 := Vector3(x0, 0.0, z1)
				floor_col_faces.append(fp00); floor_col_faces.append(fp10); floor_col_faces.append(fp11)
				floor_col_faces.append(fp00); floor_col_faces.append(fp11); floor_col_faces.append(fp01)

			if d_max > -0.15:
				var h_max := maxf(maxf(_collision_wall_height(x0, z0, d00), _collision_wall_height(x1, z0, d10)),
					maxf(_collision_wall_height(x1, z1, d11), _collision_wall_height(x0, z1, d01)))
				if h_max > 0.05 and d_min < 0.25 and d_max > 0.10:
					var cx := (x0 + x1) * 0.5
					var cz := (z0 + z1) * 0.5
					if _eval_cave_sdf(cx, cz) > 0.05:
						_append_col_box(wall_col_faces, Vector3(cx, 2.75, cz), Vector3(STEP * 0.96, 5.5, STEP * 0.96))

	return {"floor_col_faces": floor_col_faces, "wall_col_faces": wall_col_faces}


## Chiều cao vách của bản dựng trước — chỉ còn dùng làm điều kiện sinh collider vách (giữ y hệt số mặt cũ).
static func _collision_wall_height(x: float, z: float, d: float) -> float:
	if d <= 0.0:
		return -0.25
	var t := clampf(d / 1.85, 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	var crag := sin(x * 0.45 + z * 0.35) * 0.55 + cos(x * 0.9 - z * 0.6) * 0.32
	var south_drop := 0.78 if z > 18.0 else 1.0
	return smooth * (WALL_H + crag) * south_drop


## SDF hiển thị = SDF bố cục + lối cửa hang kéo dài về phía Nam (chỉ để sàn mờ dần vào bóng tối, không có collider).
static func _eval_visual_sdf(x: float, z: float) -> float:
	var d := _eval_cave_sdf(x, z)
	var d_mouth := _sd_capsule_box(x, z, 0.0, 27.5, 2.6, 5.8) + sin(z * 0.7 + x * 0.3) * 0.25
	return _smin(d, d_mouth, 1.0)


## 1 quanh ô cửa cổ (vách dựng đứng, cao hơn để ôm khung vòm & 2 bức tranh), 0 ở xa.
static func _door_region(x: float, z: float) -> float:
	var e := Vector2(x / 6.4, (z + 16.3) / 2.6).length()
	return 1.0 - smoothstep(0.75, 1.25, e)


static func _terrain_height(x: float, z: float, d: float) -> float:
	if d <= 0.0:
		return -0.3
	var dm := _door_region(x, z)
	var top := lerpf(WALL_TOP, DOOR_WALL_TOP, dm)
	var rise := lerpf(WALL_RISE, DOOR_WALL_RISE, dm)
	var t := clampf(d / rise, 0.0, 1.0)
	var s := t * t * (3.0 - 2.0 * t)
	var crag := (sin(x * 0.45 + z * 0.35) * 0.42 + cos(x * 0.9 - z * 0.6) * 0.26 + sin(x * 1.9 + z * 1.4) * 0.10) * (1.0 - dm * 0.85)
	var h := s * (top + crag)
	# Sau mép vách: gò đá phủ rêu nhấp nhô rồi chìm vào bóng tối
	var mound := clampf((d - rise) / 2.5, 0.0, 1.0)
	h += mound * (0.45 + sin(x * 0.37 - z * 0.29) * 0.35 + cos(x * 0.21 + z * 0.43) * 0.25)
	# Cửa hang: vách thấp dần ra phía Nam
	if z > 17.0:
		h *= lerpf(1.0, 0.7, clampf((z - 17.0) / 6.0, 0.0, 1.0))
	return h


## Tối dần về đen ở cửa hang phía Nam và ở rìa tấm địa hình (không lộ mép cắt).
static func _terrain_darkness(x: float, z: float) -> float:
	var mouth := smoothstep(ENTRANCE_FADE_Z.x, ENTRANCE_FADE_Z.y, z)
	var edge := 1.0 - minf(minf(x - T_X_MIN, T_X_MAX - x), minf(z - T_Z_MIN, T_Z_MAX - z)) / 4.0
	return clampf(maxf(mouth, edge), 0.0, 1.0)


static func _terrain_floor_color(x: float, z: float, d: float) -> Color:
	var n := sin(x * 0.42 + z * 0.38) * 0.5 + 0.5
	var n2 := sin(x * 1.3 - z * 0.9 + 2.1) * 0.5 + 0.5
	# Đá phiến xám xanh ẩm, sát chân vách phủ rêu
	var base := Color(0.48, 0.50, 0.50).lerp(Color(0.38, 0.41, 0.42), n * 0.8)
	var moss_amt := smoothstep(-1.8, 0.0, d) * 0.8 + smoothstep(0.72, 0.95, n2) * 0.35
	base = base.lerp(Color(0.21, 0.31, 0.20), clampf(moss_amt, 0.0, 0.85))
	# Ánh lửa trại ấm Khoang 1 (-3.8, 8.6)
	var dist_fire := Vector2(x + 3.8, z - 8.6).length()
	if dist_fire < 5.5:
		base = base.lerp(Color(0.66, 0.50, 0.34), (1.0 - dist_fire / 5.5) * 0.45)
	# Nền ướt sẫm quanh vũng nước rỉ Khoang 1
	var dist_pud := Vector2((x - 2.85) / 1.25, (z - 8.1) / 1.0).length()
	if dist_pud < 1.9:
		base = base.lerp(Color(0.16, 0.20, 0.21), (1.0 - dist_pud / 1.9) * 0.7)
	# Sắc xanh ngọc quanh Giếng Thiêng (0, -24.4)
	var dist_well := Vector2(x, z + 24.4).length()
	if dist_well < 6.5:
		base = base.lerp(Color(0.28, 0.52, 0.48), (1.0 - dist_well / 6.5) * 0.5)
	return base.lerp(Color(0.03, 0.05, 0.06), _terrain_darkness(x, z))


static func _terrain_wall_color(x: float, z: float, d: float, h: float) -> Color:
	var dm := _door_region(x, z)
	var top := lerpf(WALL_TOP, DOOR_WALL_TOP, dm)
	var rise := lerpf(WALL_RISE, DOOR_WALL_RISE, dm)
	var ht := clampf(h / top, 0.0, 1.0)
	var n1 := sin(x * 0.73 + z * 0.41) * 0.5 + 0.5
	var n2 := sin(x * 1.9 - z * 1.3 + 1.7) * 0.5 + 0.5
	var foot := Color(0.17, 0.25, 0.19)
	var stone := Color(0.34, 0.38, 0.42).lerp(Color(0.27, 0.31, 0.36), n1)
	var moss := Color(0.20, 0.33, 0.17).lerp(Color(0.29, 0.42, 0.20), n2)
	var c := foot.lerp(stone, smoothstep(0.03, 0.32, ht))
	# Vệt rêu loang trên thân vách + thảm rêu dày phủ đỉnh vách
	c = c.lerp(moss, smoothstep(0.78, 0.97, n2) * 0.45 * (1.0 - dm))
	c = c.lerp(moss, smoothstep(0.72, 0.96, ht) * (1.0 - dm * 0.6))
	# Ánh lửa ấm hắt lên chân vách Khoang 1
	var dist_fire := Vector2(x + 3.8, z - 8.6).length()
	if dist_fire < 7.5:
		c = c.lerp(Color(0.50, 0.36, 0.24), (1.0 - dist_fire / 7.5) * 0.40 * (1.0 - ht))
	# Khoang 3 ngả xanh ngọc
	if z < -17.5:
		c = c.lerp(Color(0.18, 0.38, 0.38), clampf((-17.5 - z) / 5.0, 0.0, 1.0) * 0.45 * (1.0 - ht * 0.4))
	# Sau mép vách tối dần thành khối đá đen
	c = c.lerp(Color(0.02, 0.026, 0.026), smoothstep(0.8, 5.5, d - rise))
	return c.lerp(Color(0.012, 0.016, 0.016), _terrain_darkness(x, z))


## Lưới độ cao địa hình hiển thị: {nx, nz, d, h}. Mesh, dây leo, rễ, nấm đều đọc chung lưới này.
static func _terrain_grid() -> Dictionary:
	var nx := int(round((T_X_MAX - T_X_MIN) / TERRAIN_STEP))
	var nz := int(round((T_Z_MAX - T_Z_MIN) / TERRAIN_STEP))
	var d_arr := PackedFloat32Array()
	var h_arr := PackedFloat32Array()
	d_arr.resize((nx + 1) * (nz + 1))
	h_arr.resize((nx + 1) * (nz + 1))
	for iz in range(nz + 1):
		var z := T_Z_MIN + float(iz) * TERRAIN_STEP
		for ix in range(nx + 1):
			var x := T_X_MIN + float(ix) * TERRAIN_STEP
			var d := _eval_visual_sdf(x, z)
			d_arr[iz * (nx + 1) + ix] = d
			h_arr[iz * (nx + 1) + ix] = _terrain_height(x, z, d)
	return {"nx": nx, "nz": nz, "d": d_arr, "h": h_arr}


## Độ cao mặt vách đúng như mesh (nội suy theo đúng 2 tam giác của mỗi ô lưới).
static func _grid_height(grid: Dictionary, x: float, z: float) -> float:
	var nx: int = grid["nx"]
	var nz: int = grid["nz"]
	var h: PackedFloat32Array = grid["h"]
	var fx := (x - T_X_MIN) / TERRAIN_STEP
	var fz := (z - T_Z_MIN) / TERRAIN_STEP
	var ix := clampi(int(floor(fx)), 0, nx - 1)
	var iz := clampi(int(floor(fz)), 0, nz - 1)
	var u := clampf(fx - float(ix), 0.0, 1.0)
	var v := clampf(fz - float(iz), 0.0, 1.0)
	var h00 := h[iz * (nx + 1) + ix]
	var h10 := h[iz * (nx + 1) + ix + 1]
	var h01 := h[(iz + 1) * (nx + 1) + ix]
	var h11 := h[(iz + 1) * (nx + 1) + ix + 1]
	if u >= v:
		return h00 + (h10 - h00) * u + (h11 - h10) * v
	return h00 + (h01 - h00) * v + (h11 - h01) * u


## Mặt bề mặt nhìn thấy (sàn ở y = 0, vách nhô lên trên).
static func _surface_height(grid: Dictionary, x: float, z: float) -> float:
	return maxf(_grid_height(grid, x, z), 0.0)


## Điểm chân vách (d = 0) đi từ `center` theo hướng `dir_deg` (độ, 0 = +X, 90 = +Z) trên mặt phẳng XZ.
## Trả về {pos: Vector3 (y = 0), n: Vector3 (pháp tuyến ngang hướng vào lòng hang)}.
static func _wall_anchor(center: Vector2, dir_deg: float) -> Dictionary:
	var dir := Vector2(cos(deg_to_rad(dir_deg)), sin(deg_to_rad(dir_deg)))
	var r := 0.0
	while r < 24.0 and _eval_visual_sdf(center.x + dir.x * r, center.y + dir.y * r) < 0.0:
		r += 0.25
	var lo := maxf(r - 0.25, 0.0)
	var hi := r
	for i in 14:
		var mid := (lo + hi) * 0.5
		if _eval_visual_sdf(center.x + dir.x * mid, center.y + dir.y * mid) < 0.0:
			lo = mid
		else:
			hi = mid
	var p := center + dir * hi
	var gx := _eval_visual_sdf(p.x + 0.2, p.y) - _eval_visual_sdf(p.x - 0.2, p.y)
	var gz := _eval_visual_sdf(p.x, p.y + 0.2) - _eval_visual_sdf(p.x, p.y - 0.2)
	var n := -Vector2(gx, gz).normalized()
	return {"pos": Vector3(p.x, 0.0, p.y), "n": Vector3(n.x, 0.0, n.y)}


## Mesh địa hình chia khúc theo trục Z (CHUNK_Z_EDGES): mỗi khúc 1 mesh sàn + 1 mesh vách.
## Trả về Array[Dictionary] {floor_mesh, walls_mesh, name}.
static func _build_cave_terrain_chunks(grid: Dictionary, mat_floor: Material, mat_walls: Material, mat_puddle: Material) -> Array:
	var nx: int = grid["nx"]
	var nz: int = grid["nz"]
	var d_arr: PackedFloat32Array = grid["d"]
	var h_arr: PackedFloat32Array = grid["h"]
	var chunks: Array = []
	for k in range(CHUNK_Z_EDGES.size() - 1):
		var z_hi: float = CHUNK_Z_EDGES[k]
		var z_lo: float = CHUNK_Z_EDGES[k + 1]
		var st_f := SurfaceTool.new()
		st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_w := SurfaceTool.new()
		st_w.begin(Mesh.PRIMITIVE_TRIANGLES)

		for iz in range(nz):
			var z0 := T_Z_MIN + float(iz) * TERRAIN_STEP
			var z1 := z0 + TERRAIN_STEP
			var zc := (z0 + z1) * 0.5
			if zc > z_hi or zc <= z_lo:
				continue
			for ix in range(nx):
				var x0 := T_X_MIN + float(ix) * TERRAIN_STEP
				var x1 := x0 + TERRAIN_STEP
				var i00 := iz * (nx + 1) + ix
				var i10 := i00 + 1
				var i01 := (iz + 1) * (nx + 1) + ix
				var i11 := i01 + 1
				var d00 := d_arr[i00]; var d10 := d_arr[i10]
				var d01 := d_arr[i01]; var d11 := d_arr[i11]
				var d_min := minf(minf(d00, d10), minf(d01, d11))
				var d_max := maxf(maxf(d00, d10), maxf(d01, d11))

				if d_min <= 0.35:
					_emit_quad(st_f,
						Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1),
						Vector2(x0, z0) * 0.22, Vector2(x1, z0) * 0.22, Vector2(x1, z1) * 0.22, Vector2(x0, z1) * 0.22,
						_terrain_floor_color(x0, z0, d00), _terrain_floor_color(x1, z0, d10),
						_terrain_floor_color(x1, z1, d11), _terrain_floor_color(x0, z1, d01), Vector3.UP)

				if d_max > -0.05:
					var h00 := h_arr[i00]; var h10 := h_arr[i10]
					var h01 := h_arr[i01]; var h11 := h_arr[i11]
					_emit_quad(st_w,
						Vector3(x0, h00, z0), Vector3(x1, h10, z0), Vector3(x1, h11, z1), Vector3(x0, h01, z1),
						Vector2(x0, z0) * 0.24, Vector2(x1, z0) * 0.24, Vector2(x1, z1) * 0.24, Vector2(x0, z1) * 0.24,
						_terrain_wall_color(x0, z0, d00, h00), _terrain_wall_color(x1, z0, d10, h10),
						_terrain_wall_color(x1, z1, d11, h11), _terrain_wall_color(x0, z1, d01, h01),
						Vector3.UP, 1)

		_add_path_stones(st_f, z_lo, z_hi)
		if -15.6 > z_lo and -15.6 <= z_hi:
			_add_door_arch_stones(st_w)

		var floor_mesh := ArrayMesh.new()
		st_f.generate_normals()
		st_f.generate_tangents()
		st_f.commit(floor_mesh)
		floor_mesh.surface_set_material(0, mat_floor)
		if 8.1 > z_lo and 8.1 <= z_hi:
			floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _build_puddle_arrays())
			floor_mesh.surface_set_material(1, mat_puddle)

		st_w.generate_normals()
		st_w.generate_tangents()
		var walls_mesh := st_w.commit()
		walls_mesh.surface_set_material(0, mat_walls)

		chunks.append({"floor_mesh": floor_mesh, "walls_mesh": walls_mesh})
	return chunks


## Lối đá phiến dẫn từ hành lang qua Khoang 2 tới cánh cửa cổ rồi tới Giếng Thiêng.
static func _add_path_stones(st_f: SurfaceTool, z_lo: float, z_hi: float) -> void:
	var stones := [
		Vector3(0.2, 0.0, -4.4), Vector3(-0.2, 0.0, -6.0), Vector3(0.1, 0.0, -7.6),
		Vector3(-0.3, 0.0, -9.3), Vector3(0.2, 0.0, -11.0), Vector3(-0.1, 0.0, -12.6),
		Vector3(0.0, 0.0, -14.1), Vector3(0.0, 0.0, -16.6), Vector3(0.1, 0.0, -18.8),
		Vector3(-0.1, 0.0, -20.6),
	]
	for i in stones.size():
		var p: Vector3 = stones[i]
		if p.z <= z_lo or p.z > z_hi:
			continue
		var yaw := _hash(float(i), 3.1, 7.7, 1.3) * 0.18
		var w := 1.55 + _hash(float(i), 1.9, 2.3, 4.1) * 0.2
		_add_beveled_stone(st_f, p + Vector3(0.0, 0.015, 0.0), Vector3(w, 0.07, 1.05),
			0.025, 0.96, Vector3(0.0, yaw, 0.0), 0.012, 1101.0 + float(i) * 5.0,
			Color(0.36, 0.39, 0.40), Color(0.56, 0.58, 0.58), 1.08)


## Khung vòm đá cổ ôm ô Cánh cửa cổ (z = -15.6), nằm trong mesh vách để cùng xuyên thấu.
static func _add_door_arch_stones(st_w: SurfaceTool) -> void:
	var c_bot := Color(0.30, 0.34, 0.36)
	var c_top := Color(0.56, 0.58, 0.58)
	_add_beveled_stone(st_w, Vector3(-2.55, 2.55, -15.6), Vector3(0.95, 5.2, 1.35),
		0.05, 0.96, Vector3.ZERO, 0.02, 601.0, c_bot, c_top, 1.15)
	_add_beveled_stone(st_w, Vector3( 2.55, 2.55, -15.6), Vector3(0.95, 5.2, 1.35),
		0.05, 0.96, Vector3.ZERO, 0.02, 607.0, c_bot, c_top, 1.15)
	_add_beveled_stone(st_w, Vector3( 0.00, 5.35, -15.6), Vector3(6.20, 1.15, 1.50),
		0.06, 0.98, Vector3.ZERO, 0.02, 613.0, c_bot, c_top, 1.16)


## Vũng nước rỉ góc Đông Khoang 1: mặt nước phẳng sát sàn (bề mặt riêng, vật liệu nước tối bóng).
static func _build_puddle_arrays() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pc := Vector3(2.85, 0.012, 8.1)
	var seg := 14
	for i in seg:
		var a0 := float(i) * TAU / float(seg)
		var a1 := float(i + 1) * TAU / float(seg)
		var r0 := 1.25 + sin(a0 * 3.0 + 0.7) * 0.14
		var r1 := 1.25 + sin(a1 * 3.0 + 0.7) * 0.14
		_emit_tri(st, pc,
			pc + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0 * 0.8),
			pc + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1 * 0.8),
			Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			Color(0.12, 0.20, 0.22), Color(0.08, 0.15, 0.17), Color(0.08, 0.15, 0.17), Vector3.UP)
	st.generate_normals()
	return st.commit_to_arrays()


# ==============================================================================
# 3. MESH RỄ CÂY XOẮN BUÔNG VÁCH + ĐỒ ẨN CƯ KHOANG 1 + ĐÁ TRANG TRÍ (1 MESH GỘP)
# ==============================================================================

## Chỗ rễ cổ thụ buông xuống: [tâm khoang (x, z), hướng (độ)]. Đặt ở vách Bắc/vách bên — phía camera nhìn thấy.
const ROOT_SPOTS := [
	[Vector2(0.0, 7.6), 214.0], [Vector2(0.0, 7.6), 328.0],
	[Vector2(0.0, -1.2), 180.0], [Vector2(0.0, -1.2), 0.0],
	[Vector2(0.0, -9.8), 200.0], [Vector2(0.0, -9.8), 338.0],
	[Vector2(0.0, -24.4), 205.0], [Vector2(0.0, -24.4), 270.0], [Vector2(0.0, -24.4), 335.0],
]


static func _build_roots_and_hideout_mesh(grid: Dictionary, mat_bark: Material, mat_stone: Material, mat_props: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()

	# --- Surface 0: Rễ cổ thụ xoắn bện buông từ đỉnh vách + củi đống lửa + giường/thùng gỗ ---
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROOT_SPOTS.size():
		var spot: Array = ROOT_SPOTS[i]
		_emit_twisted_root(st_b, grid, _wall_anchor(spot[0], spot[1]), 300.0 + float(i) * 17.0)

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

	# --- Surface 1: Vòng đá bếp lửa + khối đá bia cổ Khoang 2 (trang trí) + cột đá rêu Khoang 3 ---
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in 7:
		var a := float(i) * TAU / 7.0
		var pos := Vector3(-3.8 + cos(a) * 0.62, 0.13, 8.6 + sin(a) * 0.62)
		_add_beveled_stone(st_s, pos, Vector3(0.32, 0.26, 0.28), 0.03, 0.92,
			Vector3(0.0, a, 0.0), 0.012, 730.0 + float(i) * 7.0, Color(0.30, 0.32, 0.33), Color(0.56, 0.57, 0.56), 1.12)

	# Khối đá bia cổ (không còn hình khắc) ở góc Tây Khoang 2: (-4.9, 0, -10.2), xoay +0.48 rad
	var stele_pos := Vector3(-4.9, 0.0, -10.2)
	var stele_rot := Vector3(0.0, 0.48, 0.0)
	_add_beveled_stone(st_s, stele_pos + Vector3(0.0, 0.22, 0.0), Vector3(2.55, 0.44, 0.88),
		0.04, 0.95, stele_rot, 0.014, 761.0, Color(0.36, 0.40, 0.40), Color(0.62, 0.65, 0.64), 1.15)
	_add_beveled_stone(st_s, stele_pos + Vector3(0.0, 1.32, 0.0), Vector3(2.26, 1.82, 0.54),
		0.05, 0.94, stele_rot, 0.016, 767.0, Color(0.40, 0.44, 0.46), Color(0.66, 0.70, 0.70), 1.18)

	# 4 cột đá lùn rêu phong quanh Giếng Thiêng
	for i in 4:
		var a := (float(i) + 0.5) * TAU / 4.0
		var rp := Vector3(cos(a) * 4.4, 0.0, -24.4 + sin(a) * 4.4)
		var h := 1.45 if i % 2 == 0 else 1.85
		_add_beveled_stone(st_s, rp + Vector3(0.0, h * 0.5, 0.0), Vector3(0.64, h, 0.64),
			0.04, 0.92, Vector3(0.0, a, 0.02), 0.018, 790.0 + float(i) * 11.0,
			Color(0.24, 0.34, 0.30), Color(0.50, 0.58, 0.54), 1.16)

	st_s.generate_normals()
	st_s.generate_tangents()
	st_s.commit(mesh)
	mesh.surface_set_material(1, mat_stone)

	# --- Surface 2: Đệm vải trên giường + than hồng đống lửa + cuộn giấy nghi lễ ---
	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_beveled_stone(st_p, Vector3(-5.35, 0.42, 7.12), Vector3(1.02, 0.14, 1.82),
		0.03, 0.96, Vector3(0.0, 0.18, 0.0), 0.008, 811.0, Color(0.24, 0.36, 0.28), Color(0.34, 0.48, 0.38), 1.05)
	_add_beveled_stone(st_p, Vector3(-5.48, 0.52, 6.45), Vector3(0.74, 0.14, 0.38),
		0.03, 0.90, Vector3(0.0, 0.18, 0.0), 0.008, 817.0, Color(0.62, 0.56, 0.44), Color(0.78, 0.72, 0.58), 1.05)
	_add_beveled_stone(st_p, Vector3(-4.82, 0.82, 10.12), Vector3(0.46, 0.12, 0.14),
		0.02, 0.96, Vector3(0.0, 0.35, 0.0), 0.004, 823.0, Color(0.74, 0.64, 0.46), Color(0.90, 0.82, 0.64), 1.05)
	_add_beveled_stone(st_p, Vector3(-3.8, 0.12, 8.6), Vector3(0.56, 0.14, 0.56),
		0.04, 0.80, Vector3.ZERO, 0.015, 829.0, Color(0.95, 0.36, 0.10), Color(1.0, 0.74, 0.24), 1.25)

	st_p.generate_normals()
	st_p.commit(mesh)
	mesh.surface_set_material(2, mat_props)

	return mesh


## Điểm trên đường bò dọc vách: `out_d` = khoảng lùi vào trong đá tính từ chân vách (âm = ra sàn),
## `drift` = lệch ngang dọc vách, `lift` = khoảng nổi khỏi mặt đá.
static func _wall_path_point(grid: Dictionary, anchor: Dictionary, out_d: float, drift: float, lift: float) -> Vector3:
	var b: Vector3 = anchor["pos"]
	var n: Vector3 = anchor["n"]
	var tg := Vector3(n.z, 0.0, -n.x)
	var xz := b - n * out_d + tg * drift
	var y := _surface_height(grid, xz.x, xz.z)
	return Vector3(xz.x, y, xz.z) + n * lift + Vector3.UP * lift * 0.6


static func _anchor_rise(anchor: Dictionary) -> float:
	var b: Vector3 = anchor["pos"]
	return lerpf(WALL_RISE, DOOR_WALL_RISE, _door_region(b.x, b.z))


## Bó 3 rễ xoắn bện vào nhau: bò trên gò đá phía trên → vắt qua mép → buông dọc vách → loang ra sàn.
static func _emit_twisted_root(st: SurfaceTool, grid: Dictionary, anchor: Dictionary, seed: float) -> void:
	var n: Vector3 = anchor["n"]
	var tg := Vector3(n.z, 0.0, -n.x)
	var rise := _anchor_rise(anchor)
	var steps := 20
	var side := _hash(seed, 1.0, 2.0, 3.0)
	var core: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var out_d := lerpf(rise + 1.8, -0.7, pow(t, 0.9))
		var drift := sin(t * PI * 1.2 + seed) * 0.35 + t * side * 0.6
		core.append(_wall_path_point(grid, anchor, out_d, drift, 0.2))
	var bark_dark := Color(0.56, 0.44, 0.32)
	var bark_moss := Color(0.50, 0.60, 0.38)
	for k in 3:
		var strand: Array[Vector3] = []
		for i in core.size():
			var t := float(i) / float(core.size() - 1)
			var th := t * TAU * 1.6 + float(k) * TAU / 3.0 + seed
			var rt := 0.17 * (1.0 - t * 0.35)
			strand.append(core[i] + (tg * cos(th) + n * sin(th) * 0.8 + Vector3.UP * sin(th) * 0.3) * rt)
		_emit_root_tube(st, strand, 0.13, 0.05, 6, bark_dark, bark_moss)
	# 2 rễ con tách ra giữa vách, chạm sàn
	for j in 2:
		var i0 := 9 + j * 4
		var sgn := -1.0 if j == 0 else 1.0
		var p0 := core[i0]
		var p2 := _wall_path_point(grid, anchor, -0.9 - float(j) * 0.3, sgn * (1.1 + side * 0.3), 0.05)
		var p1 := (p0 + p2) * 0.5 + n * 0.35 + tg * sgn * 0.25
		_emit_root_tube(st, _sample_bezier_2(p0, p1, p2, 8, 0.06, seed + float(j)), 0.07, 0.025, 5, bark_dark, bark_moss)


# ==============================================================================
# 3b. MESH PHÁT SÁNG: DÂY LEO XANH NGỌC, NẤM, TINH THỂ (1 MESH, SHADER cave_glow_vine)
# ==============================================================================

## Chỗ mọc dây leo: [tâm khoang (x, z), hướng (độ)]. Tránh 2 bức tranh (±4.1, -14.9) và cánh cửa.
const VINE_SPOTS := [
	[Vector2(0.0, 17.0), 0.0], [Vector2(0.0, 15.0), 180.0],
	[Vector2(0.0, 7.6), 196.0], [Vector2(0.0, 7.6), 238.0], [Vector2(0.0, 7.6), 282.0], [Vector2(0.0, 7.6), 304.0], [Vector2(0.0, 7.6), 346.0],
	[Vector2(0.0, 0.4), 180.0], [Vector2(0.0, -2.6), 0.0],
	[Vector2(0.0, -9.8), 168.0], [Vector2(0.0, -9.8), 190.0], [Vector2(0.0, -9.8), 212.0],
	[Vector2(0.0, -9.8), 328.0], [Vector2(0.0, -9.8), 350.0], [Vector2(0.0, -9.8), 12.0],
	[Vector2(0.0, -24.4), 150.0], [Vector2(0.0, -24.4), 176.0], [Vector2(0.0, -24.4), 198.0], [Vector2(0.0, -24.4), 222.0],
	[Vector2(0.0, -24.4), 246.0], [Vector2(0.0, -24.4), 258.0], [Vector2(0.0, -24.4), 286.0], [Vector2(0.0, -24.4), 300.0],
	[Vector2(0.0, -24.4), 318.0], [Vector2(0.0, -24.4), 342.0], [Vector2(0.0, -24.4), 6.0], [Vector2(0.0, -24.4), 30.0],
]

## Cụm nấm / tinh thể phát sáng ở chân vách: [tâm khoang, hướng, loại (0 = nấm, 1 = tinh thể)].
const FLORA_SPOTS := [
	[Vector2(0.0, 15.0), 0.0, 1], [Vector2(0.0, 17.0), 180.0, 0],
	[Vector2(0.0, 7.6), 226.0, 0], [Vector2(0.0, 7.6), 292.0, 1], [Vector2(0.0, 7.6), 336.0, 0], [Vector2(0.0, 7.6), 20.0, 0],
	[Vector2(0.0, -1.2), 160.0, 1], [Vector2(0.0, -1.2), 20.0, 0],
	[Vector2(0.0, -9.8), 160.0, 0], [Vector2(0.0, -9.8), 200.0, 1], [Vector2(0.0, -9.8), 342.0, 0], [Vector2(0.0, -9.8), 20.0, 1],
	[Vector2(0.0, -24.4), 140.0, 1], [Vector2(0.0, -24.4), 186.0, 0], [Vector2(0.0, -24.4), 232.0, 1],
	[Vector2(0.0, -24.4), 266.0, 0], [Vector2(0.0, -24.4), 310.0, 1], [Vector2(0.0, -24.4), 352.0, 0], [Vector2(0.0, -24.4), 40.0, 1],
]

const VINE_COLOR := Color(0.04, 0.40, 0.33)
const BUD_COLOR := Color(0.20, 0.72, 0.58)
const CAP_COLOR := Color(0.10, 0.46, 0.62)
const CRYSTAL_COLOR := Color(0.16, 0.52, 0.66)
const STEM_COLOR := Color(0.05, 0.10, 0.10)


static func _build_glow_flora_mesh(grid: Dictionary, mat_glow: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in VINE_SPOTS.size():
		var spot: Array = VINE_SPOTS[i]
		_emit_glow_vine(st, grid, _wall_anchor(spot[0], spot[1]), 40.0 + float(i) * 13.0)
	for i in FLORA_SPOTS.size():
		var spot: Array = FLORA_SPOTS[i]
		var anchor := _wall_anchor(spot[0], spot[1])
		if int(spot[2]) == 0:
			_emit_mushroom_cluster(st, anchor, 500.0 + float(i) * 7.0)
		else:
			_emit_crystal_cluster(st, anchor, 600.0 + float(i) * 7.0)
	_emit_door_frame_vines(st)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_glow)
	return mesh


## Màu phát sáng kèm pha nhịp sáng (alpha) cho shader cave_glow_vine.
static func _glow(c: Color, phase: float) -> Color:
	return Color(c.r, c.g, c.b, fposmod(phase, 1.0))


static func _emit_glow_vine(st: SurfaceTool, grid: Dictionary, anchor: Dictionary, seed: float) -> void:
	var rise := _anchor_rise(anchor)
	var steps := 22
	var side := _hash(seed, 1.0, 2.0, 3.0)
	var phase := _hash(seed, 4.0, 5.0, 6.0) * 0.5 + 0.5
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var out_d := lerpf(rise * 1.1, -0.3, pow(t, 0.85))
		var drift := sin(t * PI * 2.6 + seed) * 0.5 + sin(t * PI * 6.0 + seed * 2.0) * 0.12 + t * side * 0.9
		pts.append(_wall_path_point(grid, anchor, out_d, drift, 0.08))
	var col := _glow(VINE_COLOR, phase)
	_emit_root_tube(st, pts, 0.055, 0.032, 5, col, col)
	for i in range(1, pts.size(), 2):
		var r := 0.05 + (_hash(seed, float(i), 1.0, 2.0) * 0.5 + 0.5) * 0.05
		_emit_glow_bud(st, pts[i], r, _glow(BUD_COLOR, phase + float(i) * 0.07))


## Dây leo quấn khung vòm cửa cổ: lên trụ trái → vắt qua mặt trước xà ngang → xuống trụ phải.
static func _emit_door_frame_vines(st: SurfaceTool) -> void:
	for sgn in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in range(15):
			var t := float(i) / 14.0
			var y := lerpf(0.05, 4.75, t)
			pts.append(Vector3(sgn * (2.92 + sin(t * 9.0 + sgn) * 0.10), y, -14.84))
		for i in range(1, 9):
			var t := float(i) / 8.0
			var x: float = sgn * lerpf(2.92, 0.05, t)
			var y := 4.95 + sin(t * PI) * 0.25 - t * 0.05 + sin(t * 11.0) * 0.05
			pts.append(Vector3(x, y, -14.76))
		var col := _glow(VINE_COLOR, 0.25 if sgn < 0.0 else 0.65)
		_emit_root_tube(st, pts, 0.06, 0.04, 5, col, col)
		for i in range(2, pts.size(), 3):
			_emit_glow_bud(st, pts[i] + Vector3(0.0, 0.0, 0.04), 0.09, _glow(BUD_COLOR, float(i) * 0.09))


## Nụ / lá phát sáng hình bát diện nhỏ.
static func _emit_glow_bud(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var ax := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	var top := c + Vector3(0.0, r * 1.3, 0.0)
	var bot := c - Vector3(0.0, r * 0.9, 0.0)
	for i in 4:
		var a: Vector3 = c + ax[i]
		var b: Vector3 = c + ax[(i + 1) % 4]
		var mid := (a + b) * 0.5
		_emit_tri(st, top, a, b, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col, col, col, (mid - c + Vector3.UP * r).normalized())
		_emit_tri(st, bot, a, b, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col, col, col, (mid - c - Vector3.UP * r).normalized())


static func _emit_mushroom_cluster(st: SurfaceTool, anchor: Dictionary, seed: float) -> void:
	var b: Vector3 = anchor["pos"]
	var n: Vector3 = anchor["n"]
	var tg := Vector3(n.z, 0.0, -n.x)
	var count := 4 + int(_hash(seed, 1.0, 1.0, 1.0) * 1.5 + 1.5)
	for i in count:
		var hs := seed + float(i) * 3.3
		var off := tg * _hash(hs, 2.0, 0.0, 0.0) * 0.7 + n * (0.18 + (_hash(hs, 3.0, 0.0, 0.0) * 0.5 + 0.5) * 0.45)
		var base := b + off
		var h := 0.16 + (_hash(hs, 4.0, 0.0, 0.0) * 0.5 + 0.5) * 0.26
		var rc := 0.08 + (_hash(hs, 5.0, 0.0, 0.0) * 0.5 + 0.5) * 0.10
		var lean := (tg * _hash(hs, 6.0, 0.0, 0.0) + n * 0.4) * 0.06
		var top := base + Vector3(0.0, h, 0.0) + lean
		var phase := _hash(hs, 7.0, 0.0, 0.0) * 0.5 + 0.5
		_emit_root_tube(st, [base, top], 0.025, 0.02, 4, _glow(STEM_COLOR, phase), _glow(STEM_COLOR, phase))
		var cap := _glow(CAP_COLOR, phase)
		var under := _glow(CAP_COLOR * 0.45, phase)
		var apex := top + Vector3(0.0, rc * 0.7, 0.0)
		var seg := 7
		for s in seg:
			var a0 := float(s) * TAU / float(seg)
			var a1 := float(s + 1) * TAU / float(seg)
			var p0 := top + Vector3(cos(a0) * rc, -rc * 0.15, sin(a0) * rc)
			var p1 := top + Vector3(cos(a1) * rc, -rc * 0.15, sin(a1) * rc)
			var mid := (p0 + p1) * 0.5
			_emit_tri(st, apex, p0, p1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, cap, cap, cap, (mid - top + Vector3.UP * rc).normalized())
			_emit_tri(st, top, p0, p1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, under, under, under, Vector3.DOWN)


static func _emit_crystal_cluster(st: SurfaceTool, anchor: Dictionary, seed: float) -> void:
	var b: Vector3 = anchor["pos"]
	var n: Vector3 = anchor["n"]
	var tg := Vector3(n.z, 0.0, -n.x)
	var count := 3 + int(_hash(seed, 1.0, 1.0, 1.0) + 1.0)
	for i in count:
		var hs := seed + float(i) * 2.7
		var base := b + tg * _hash(hs, 2.0, 0.0, 0.0) * 0.55 + n * (0.12 + (_hash(hs, 3.0, 0.0, 0.0) * 0.5 + 0.5) * 0.3)
		var h := 0.32 + (_hash(hs, 4.0, 0.0, 0.0) * 0.5 + 0.5) * 0.48
		var r := 0.06 + (_hash(hs, 5.0, 0.0, 0.0) * 0.5 + 0.5) * 0.07
		var axis := (Vector3.UP + n * 0.35 + tg * _hash(hs, 6.0, 0.0, 0.0) * 0.45).normalized()
		var side_a := axis.cross(tg).normalized()
		var side_b := axis.cross(side_a).normalized()
		var tip := base + axis * h
		var foot := base - axis * 0.05
		var ring_c := base + axis * h * 0.28
		var col := _glow(CRYSTAL_COLOR, _hash(hs, 7.0, 0.0, 0.0) * 0.5 + 0.5)
		var seg := 5
		for s in seg:
			var a0 := float(s) * TAU / float(seg)
			var a1 := float(s + 1) * TAU / float(seg)
			var p0 := ring_c + (side_a * cos(a0) + side_b * sin(a0)) * r
			var p1 := ring_c + (side_a * cos(a1) + side_b * sin(a1)) * r
			var out_d := ((p0 + p1) * 0.5 - ring_c).normalized()
			_emit_tri(st, tip, p0, p1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col, col, col, out_d + axis * 0.3)
			_emit_tri(st, foot, p0, p1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col, col, col, out_d - axis * 0.3)


# ==============================================================================
# 4. MESH CÁNH CỬA ĐÁ CỔ, KHUNG TRANH, GIẾNG THIÊNG & CỬA HANG BÊN THÁC
# ==============================================================================

static func _build_ancient_door_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Phiến cửa đá cổ lớn (rộng 4.4 m, cao 4.9 m, dày 0.72 m)
	_add_beveled_stone(st, Vector3(0.0, 2.45, 0.0), Vector3(4.36, 4.90, 0.70),
		0.06, 0.99, Vector3.ZERO, 0.016, 901.0, Color(0.30, 0.34, 0.35), Color(0.54, 0.57, 0.57), 1.18)
	var carve_a := Color(0.40, 0.45, 0.45)
	var carve_b := Color(0.66, 0.70, 0.68)
	for sz in [-1.0, 1.0]:
		# 2 dải viền chạm nổi hai bên
		_add_beveled_stone(st, Vector3(-1.52, 2.45, sz * 0.38), Vector3(0.42, 4.30, 0.14),
			0.025, 0.98, Vector3.ZERO, 0.008, 911.0 + sz, carve_a, carve_b, 1.20)
		_add_beveled_stone(st, Vector3( 1.52, 2.45, sz * 0.38), Vector3(0.42, 4.30, 0.14),
			0.025, 0.98, Vector3.ZERO, 0.008, 919.0 + sz, carve_a, carve_b, 1.20)
		_add_antler_relief(st, sz * 0.37, carve_a, carve_b)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_stone)
	return mesh


## Phù điêu Mộc Hươu trên mặt cửa (z = mặt cửa): vòng hạt giống ở giữa, gạc hươu vươn lên, rễ cây toả xuống.
static func _add_antler_relief(st: SurfaceTool, z: float, col_a: Color, col_b: Color) -> void:
	var ring: Array[Vector3] = []
	for i in range(17):
		var a := float(i) / 16.0 * TAU
		ring.append(Vector3(cos(a) * 0.38, 1.75 + sin(a) * 0.38, z))
	_emit_root_tube(st, ring, 0.06, 0.06, 5, col_a, col_b)
	_add_beveled_stone(st, Vector3(0.0, 1.75, z), Vector3(0.30, 0.30, 0.10),
		0.02, 1.0, Vector3(0.0, 0.0, PI * 0.25), 0.004, 931.0 + z, col_a, col_b, 1.2)
	for sgn in [-1.0, 1.0]:
		var s: float = sgn
		# Nhánh gạc chính
		var beam := _sample_bezier_2(Vector3(s * 0.12, 2.12, z), Vector3(s * 0.95, 2.6, z), Vector3(s * 0.80, 4.35, z), 9, 0.0, 0.0)
		_emit_root_tube(st, beam, 0.075, 0.045, 5, col_a, col_b)
		# 3 chạc gạc
		var tines := [
			[Vector3(s * 0.52, 2.50, z), Vector3(s * 1.00, 2.62, z), Vector3(s * 1.15, 3.00, z)],
			[Vector3(s * 0.82, 3.15, z), Vector3(s * 1.10, 3.45, z), Vector3(s * 1.18, 3.90, z)],
			[Vector3(s * 0.86, 3.70, z), Vector3(s * 0.55, 3.95, z), Vector3(s * 0.42, 4.30, z)],
		]
		for tn in tines:
			_emit_root_tube(st, _sample_bezier_2(tn[0], tn[1], tn[2], 6, 0.0, 0.0), 0.05, 0.028, 5, col_a, col_b)
		# Rễ toả xuống chân cửa
		var root := _sample_bezier_2(Vector3(s * 0.10, 1.38, z), Vector3(s * 0.20, 0.80, z), Vector3(s * 0.75, 0.32, z), 7, 0.0, 0.0)
		_emit_root_tube(st, root, 0.05, 0.03, 5, col_a, col_b)
	_emit_root_tube(st, _sample_bezier_2(Vector3(0.0, 1.37, z), Vector3(0.0, 0.85, z), Vector3(0.0, 0.30, z), 5, 0.0, 0.0), 0.05, 0.035, 5, col_a, col_b)


## Khung tranh đá cổ (mặt tranh nằm ở z = 0, hướng +Z): phiến đá nền gắn vào vách + 4 thanh viền + bậu dưới + đá chóp.
static func _build_picture_frame_mesh(mat_stone: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := PICTURE_SIZE.x
	var h := PICTURE_SIZE.y
	var b := 0.16
	var back_bot := Color(0.22, 0.25, 0.26)
	var back_top := Color(0.38, 0.41, 0.42)
	var rim_bot := Color(0.40, 0.42, 0.42)
	var rim_top := Color(0.68, 0.68, 0.64)
	# Phiến đá nền lùi sâu vào vách (che khe giữa tranh và mặt vách nghiêng)
	_add_beveled_stone(st, Vector3(0.0, 0.0, -0.42), Vector3(w + 0.62, h + 0.62, 0.80),
		0.06, 0.97, Vector3.ZERO, 0.02, 1301.0, back_bot, back_top, 1.10)
	# 4 thanh viền nổi
	_add_beveled_stone(st, Vector3(0.0, h * 0.5 + b * 0.5, 0.03), Vector3(w + b * 2.0, b, 0.17),
		0.025, 0.98, Vector3.ZERO, 0.006, 1307.0, rim_bot, rim_top, 1.18)
	_add_beveled_stone(st, Vector3(-w * 0.5 - b * 0.5, 0.0, 0.03), Vector3(b, h, 0.17),
		0.025, 0.98, Vector3.ZERO, 0.006, 1311.0, rim_bot, rim_top, 1.18)
	_add_beveled_stone(st, Vector3(w * 0.5 + b * 0.5, 0.0, 0.03), Vector3(b, h, 0.17),
		0.025, 0.98, Vector3.ZERO, 0.006, 1313.0, rim_bot, rim_top, 1.18)
	# Bậu đá dưới nhô ra
	_add_beveled_stone(st, Vector3(0.0, -h * 0.5 - b * 0.5 - 0.02, 0.06), Vector3(w + b * 2.0 + 0.14, b + 0.04, 0.26),
		0.03, 0.98, Vector3.ZERO, 0.006, 1317.0, rim_bot, rim_top, 1.18)
	# Đá chóp trên đỉnh khung
	_add_beveled_stone(st, Vector3(0.0, h * 0.5 + b + 0.09, 0.0), Vector3(0.46, 0.18, 0.20),
		0.03, 0.80, Vector3.ZERO, 0.006, 1321.0, rim_bot, rim_top, 1.18)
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
		chunks: Array,
		roots_props_mesh: ArrayMesh,
		glow_mesh: ArrayMesh,
		door_mesh: ArrayMesh,
		frame_mesh: ArrayMesh,
		well_mesh: ArrayMesh,
		floor_col_faces: PackedVector3Array,
		wall_col_faces: PackedVector3Array,
		tex_sparkle: Texture2D,
		picture_tex: Texture2D,
		tile_shader: Shader,
		shaft_shader: Shader) -> Node3D:
	var root := Node3D.new()
	root.name = "RitualKeeperCave"

	# --- A. WorldEnvironment: tối sâu, ánh sáng do lửa / dây leo / giếng quyết định ---
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.014, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.42)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.fog_enabled = false
	we.environment = env
	_add(root, we, root)

	var rim := DirectionalLight3D.new()
	rim.name = "CavernRimLight"
	rim.add_to_group(&"sun")
	rim.rotation_degrees = Vector3(-56.0, 22.0, 0.0)
	rim.light_color = Color(0.70, 0.84, 0.90)
	rim.light_energy = 0.32
	rim.shadow_enabled = false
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

	# --- C. Environment (mesh gộp, địa hình chia khúc theo Z) ---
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
	vmat.albedo_color = Color(0.010, 0.014, 0.014)
	vm.material = vmat
	void_mi.mesh = vm
	_add(env_node, void_mi, root)

	for i in chunks.size():
		var floor_mi := MeshInstance3D.new()
		floor_mi.name = "CavernFloor_%d" % i
		floor_mi.mesh = chunks[i]["floor_mesh"]
		floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(env_node, floor_mi, root)

		var walls_mi := MeshInstance3D.new()
		walls_mi.name = "CavernWalls_%d" % i
		walls_mi.mesh = chunks[i]["walls_mesh"]
		_add(env_node, walls_mi, root)

	var props_mi := MeshInstance3D.new()
	props_mi.name = "RootsAndHideoutProps"
	props_mi.mesh = roots_props_mesh
	_add(env_node, props_mi, root)

	var glow_mi := MeshInstance3D.new()
	glow_mi.name = "GlowVinesAndFlora"
	glow_mi.mesh = glow_mesh
	glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(env_node, glow_mi, root)

	# Cột sáng mềm từ giếng trời rọi xuống Giếng Thiêng (Khoang 3)
	var beam_mi := _make_sunbeam_node(shaft_shader)
	beam_mi.position = Vector3(0.0, 5.2, -24.4)
	_add(env_node, beam_mi, root)

	# --- D. Ánh sáng chuyển dần theo đường đi: Khoang 1 ấm → Khoang 2 trung tính → Khoang 3 xanh ngọc ---
	var lights := Node3D.new()
	lights.name = "Lights"
	_add(root, lights, root)

	_add_omni(lights, "EntranceWaterfallBounce", Vector3(0.0, 3.6, 22.0), Color(0.62, 0.86, 0.96), 1.8, 14.0, root)
	_add_omni(lights, "HideoutCampfireLight", Vector3(-3.8, 1.35, 8.6), Color(1.0, 0.60, 0.26), 3.6, 12.0, root)
	_add_omni(lights, "Chamber1FillLight", Vector3(2.8, 5.0, 6.5), Color(0.86, 0.78, 0.64), 1.0, 12.0, root)
	_add_omni(lights, "CorridorLight", Vector3(0.0, 4.0, -1.2), Color(0.50, 0.78, 0.70), 1.1, 9.0, root)
	_add_omni(lights, "PuzzleHallLight", Vector3(0.0, 6.0, -9.6), Color(0.74, 0.84, 0.86), 1.6, 14.0, root)
	_add_omni(lights, "WellChamberSkyLight", Vector3(0.0, 7.2, -24.4), Color(0.60, 1.0, 0.86), 2.6, 16.0, root)
	_add_omni(lights, "WellTealUplight", Vector3(0.0, 2.5, -29.5), Color(0.30, 0.95, 0.80), 1.2, 8.0, root)

	# Tia lửa trại, đom đóm Khoang 1–2, bào tử Khoang 3, bụi sáng trong cột sáng giếng trời
	var fire_p := _make_particles("CampfireEmbers", Vector3(-3.8, 0.35, 8.6), tex_sparkle,
		Color(1.0, 0.66, 0.22), Color(1.0, 0.36, 0.10), 12, 0.45, 0.16)
	_add(lights, fire_p, root)
	_add(lights, _make_ambient_particles("FirefliesChamber1", Vector3(0.0, 1.6, 7.0), Vector3(6.0, 1.2, 5.5), tex_sparkle,
		Color(0.92, 1.0, 0.52), Color(0.50, 0.92, 0.36), 24, 0.09, 6.0, 0.28, 0.0), root)
	_add(lights, _make_ambient_particles("FirefliesChamber2", Vector3(0.0, 1.8, -9.8), Vector3(6.0, 1.3, 4.5), tex_sparkle,
		Color(0.62, 1.0, 0.78), Color(0.30, 0.90, 0.70), 20, 0.08, 6.0, 0.26, 0.0), root)
	_add(lights, _make_ambient_particles("SporesWellChamber", Vector3(0.0, 0.9, -24.4), Vector3(6.0, 0.7, 6.0), tex_sparkle,
		Color(0.56, 1.0, 0.88), Color(0.20, 0.80, 0.72), 40, 0.07, 7.0, 0.16, 0.05), root)
	_add(lights, _make_ambient_particles("ShaftDustMotes", Vector3(0.0, 3.4, -24.4), Vector3(1.6, 3.0, 1.6), tex_sparkle,
		Color(0.92, 1.0, 0.92), Color(0.60, 0.92, 0.80), 30, 0.05, 8.0, 0.08, -0.02), root)

	# --- E. Câu đố Cánh cửa cổ (Khoang 2): ghép tranh trượt Mộc Hươu ---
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

	# Bên trái cửa: tranh gốc (chỉ xem). Bên phải cửa: tranh bị xáo, chỗ ghép.
	var solved_cells: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8]
	var scramble_board := SlidingPuzzleBoard.new()
	scramble_board.apply_directions(load(PUZZLE_CTRL_SCRIPT).get_script_constant_map()["SCRAMBLE"])
	var original := _add_picture_frame(puzzle_root, "OriginalPictureFrame", -1.0, "Xem bức tranh cổ", frame_mesh,
		_make_picture_material(tile_shader, picture_tex, solved_cells, 0.0), root)
	var puzzle_frame := _add_picture_frame(puzzle_root, "PuzzlePictureFrame", 1.0, "Ghép bức tranh", frame_mesh,
		_make_picture_material(tile_shader, picture_tex, scramble_board.cells, 0.012), root)

	puzzle_root.set(&"picture_texture", picture_tex)
	puzzle_root.set(&"original_interactable", original["interactable"])
	puzzle_root.set(&"puzzle_interactable", puzzle_frame["interactable"])
	puzzle_root.set(&"puzzle_picture_mesh", puzzle_frame["picture"])
	puzzle_root.set(&"door_mesh", door_mi)
	puzzle_root.set(&"door_blocker", door_blocker)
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

	# Chặn va chạm cho đống lửa & giường/thùng góc Tây Khoang 1 + khối đá bia cổ Khoang 2
	_add_cyl_col(cols, "CampfireCollider", Vector3(-3.8, 0.45, 8.6), 0.72, 0.9, root)
	_add_box_col(cols, "HideoutBedCollider", Vector3(-5.35, 0.45, 7.1), Vector3(1.25, 0.9, 2.15), root)
	_add_box_col(cols, "HideoutCrateCollider", Vector3(-4.85, 0.45, 10.15), Vector3(0.95, 0.9, 0.95), root)
	var rel_col := _add_box_col(cols, "AncientSteleCollider", Vector3(-4.9, 1.1, -10.2), Vector3(2.55, 2.2, 0.95), root)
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

	# Dấu mục tiêu minimap cho MQ-MOC-06B (bức tranh ghép bên phải cửa & Giếng Thiêng)
	var qt_script := load("res://scripts/quests/quest_target.gd")
	if qt_script != null:
		var qt_puz := Marker3D.new()
		qt_puz.name = "Target_06B_Puzzle"
		qt_puz.position = (puzzle_frame["root"] as Node3D).position + Vector3(0.0, -0.25, 0.3)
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
	exit_zone.set(&"target_scene_path", OUTSIDE_SCENE_PATH)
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


## Khung tranh đá gắn lên vách Bắc Khoang 2 cạnh cửa (side = -1: bên trái, +1: bên phải nhìn từ phía Nam).
## Tìm chân vách theo SDF, xoay mặt tranh vào lòng hang. Trả về {root, picture, interactable}.
static func _add_picture_frame(parent: Node3D, node_name: String, side: float, prompt_text: String, frame_mesh: ArrayMesh, picture_mat: ShaderMaterial, owner_root: Node) -> Dictionary:
	var anchor := _wall_anchor(Vector2(side * FRAME_X, -12.0), 270.0)
	var b: Vector3 = anchor["pos"]
	var n: Vector3 = anchor["n"]
	var frame := Node3D.new()
	frame.name = node_name
	frame.position = Vector3(b.x, FRAME_Y, b.z) + n * 0.02
	frame.rotation = Vector3(0.0, atan2(n.x, n.z), 0.0)
	_add(parent, frame, owner_root)

	var frame_mi := MeshInstance3D.new()
	frame_mi.name = "FrameMesh"
	frame_mi.mesh = frame_mesh
	_add(frame, frame_mi, owner_root)

	var pic := MeshInstance3D.new()
	pic.name = "Picture"
	pic.position = Vector3(0.0, 0.0, 0.004)
	pic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = PICTURE_SIZE
	quad.material = picture_mat
	pic.mesh = quad
	_add(frame, pic, owner_root)

	# Chặn người chơi đi xuyên khung tranh (khung nhô ra trước vách)
	var body := StaticBody3D.new()
	body.name = "FrameCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(frame, body, owner_root)
	_add_box_col(body, "CollisionShape3D", Vector3(0.0, -0.4, -0.15), Vector3(PICTURE_SIZE.x + 0.5, 3.0, 0.5), owner_root)

	var prompt := Marker3D.new()
	prompt.name = "PromptPoint"
	prompt.position = Vector3(0.0, PICTURE_SIZE.y * 0.5 + 0.55, 0.3)
	_add(frame, prompt, owner_root)

	var inter := _make_interactable(frame, "Interactable", Vector3(0.0, -1.25, 0.9), 1.5, prompt_text, prompt, owner_root)

	_add_omni(frame, "FrameLight", Vector3(0.0, 1.1, 1.0), Color(1.0, 0.86, 0.62), 1.4, 4.5, owner_root)
	return {"root": frame, "picture": pic, "interactable": inter}


static func _make_picture_material(tile_shader: Shader, tex: Texture2D, cells: Array[int], gap_width: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = tile_shader
	mat.set_shader_parameter(&"picture", tex)
	mat.set_shader_parameter(&"cell_tile", PackedInt32Array(cells))
	mat.set_shader_parameter(&"grid_size", 3)
	mat.set_shader_parameter(&"gap_width", gap_width)
	mat.set_shader_parameter(&"brightness", 0.82)
	mat.set_shader_parameter(&"glow", 0.0)
	return mat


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
# 7. VẬT LIỆU & TIỆN ÍCH HÌNH HỌC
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
	var mat := ShaderMaterial.new()
	mat.resource_name = "RitualCave_RockSeeThrough"
	mat.shader = shader
	mat.set_shader_parameter(&"albedo_texture", albedo_tex)
	mat.set_shader_parameter(&"albedo_color", Color(1.0, 1.0, 1.0, 1.0))
	mat.set_shader_parameter(&"tex_scale", 0.2)
	mat.set_shader_parameter(&"detail_strength", 0.6)
	mat.set_shader_parameter(&"texture_color_mix", 0.3)
	mat.set_shader_parameter(&"roughness_val", 0.92)
	mat.set_shader_parameter(&"backface_color", Color(0.03, 0.04, 0.042, 1.0))
	mat.set_shader_parameter(&"enable_see_through", true)
	mat.set_shader_parameter(&"fade_opacity", 0.10)
	mat.set_shader_parameter(&"cutout_radius", 8.0)
	mat.set_shader_parameter(&"view_slope", 1.732)
	return mat


static func _make_glow_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = "RitualCave_GlowFlora"
	mat.shader = shader
	mat.set_shader_parameter(&"emission_energy", 1.7)
	mat.set_shader_parameter(&"pulse_speed", 1.3)
	mat.set_shader_parameter(&"pulse_depth", 0.45)
	mat.set_shader_parameter(&"albedo_mix", 0.35)
	return mat


static func _make_puddle_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RitualCave_SeepPuddle"
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.0
	mat.metallic_specular = 0.9
	mat.roughness = 0.06
	# Ánh dây leo xanh ngọc phản chiếu mờ trên mặt nước
	mat.emission_enabled = true
	mat.emission = Color(0.04, 0.16, 0.15)
	mat.emission_energy_multiplier = 0.35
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


static func _make_sunbeam_node(shaft_shader: Shader) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "SkylightSunbeam"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 3.15
	cyl.height = 10.6
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.resource_name = "RitualCave_LightShaft"
	mat.shader = shaft_shader
	mat.set_shader_parameter(&"beam_color", Color(0.45, 0.95, 0.78, 1.0))
	mat.set_shader_parameter(&"intensity", 0.16)
	mat.set_shader_parameter(&"edge_power", 2.2)
	cyl.material = mat
	mi.mesh = cyl
	return mi


## Hạt lơ lửng trong khối hộp (đom đóm / bào tử / bụi sáng): trôi chậm mọi hướng, nhấp nháy theo color ramp.
static func _make_ambient_particles(
		node_name: String, pos: Vector3, extents: Vector3, tex: Texture2D,
		col_a: Color, col_b: Color, amount: int, qsize: float, lifetime: float, speed: float, gravity_y: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.visibility_aabb = AABB(-extents - Vector3.ONE * 2.0, (extents + Vector3.ONE * 2.0) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.lifetime_randomness = 0.35
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.damping_min = 0.02
	pm.damping_max = 0.08
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.34, 0.5, 0.68, 0.84, 1.0])
	grad.colors = PackedColorArray([
		Color(col_a.r, col_a.g, col_a.b, 0.0),
		Color(col_a.r, col_a.g, col_a.b, 0.95),
		Color(col_b.r, col_b.g, col_b.b, 0.35),
		Color(col_a.r, col_a.g, col_a.b, 0.9),
		Color(col_b.r, col_b.g, col_b.b, 0.3),
		Color(col_a.r, col_a.g, col_a.b, 0.8),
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


## sg = nhóm làm mượt pháp tuyến của SurfaceTool (-1 = phẳng từng mặt; địa hình dùng 1 để vách mượt).
static func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, c0: Color, c1: Color, c2: Color, c3: Color, out_dir: Vector3, sg: int = -1) -> void:
	_emit_tri(st, p0, p1, p2, uv0, uv1, uv2, c0, c1, c2, out_dir, sg)
	_emit_tri(st, p0, p2, p3, uv0, uv2, uv3, c0, c2, c3, out_dir, sg)


static func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, c0: Color, c1: Color, c2: Color, out_dir: Vector3, sg: int = -1) -> void:
	var a := p0; var b := p1; var c := p2
	var ua := uv0; var ub := uv1; var uc := uv2
	var ca := c0; var cb := c1; var cc := c2
	if (c - a).cross(b - a).dot(out_dir) < 0.0:
		var tp := b; b = c; c = tp
		var tu := ub; ub = uc; uc = tu
		var tc := cb; cb = cc; cc = tc
	st.set_smooth_group(sg); st.set_color(ca); st.set_uv(ua); st.add_vertex(a)
	st.set_smooth_group(sg); st.set_color(cb); st.set_uv(ub); st.add_vertex(b)
	st.set_smooth_group(sg); st.set_color(cc); st.set_uv(uc); st.add_vertex(c)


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
