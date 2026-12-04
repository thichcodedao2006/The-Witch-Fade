@tool
extends EditorScript
## ==============================================================================
## Dựng Scene hang bên trong Tổ Ong v5 ("Hang Tuyến Tính Chữ S + Tường Mỏng Tối Ưu + Đại Sảnh Ong Chúa")
##   res://levels/level1/beehive_interior.tscn
##
## Nâng cấp chính v5:
##   1. Bố cục TUYẾN TÍNH hình chữ S 4 phòng (KHÔNG còn phân nhánh / đi vòng lặp):
##      - Phòng 1 (Tiền Sảnh Cửa Hang, y=7.0) -> ngoặt Tây xuống Phòng 2 (Kho Mật Tây, y=4.5)
##      - -> băng sang Đông xuống Phòng 3 (Phòng Ấu Trùng Đông, y=2.0)
##      - -> ngoặt vào trục giữa tiến thẳng theo 1 LỐI DUY NHẤT lên Phòng 4 (Đại Sảnh Ong Chúa, y=0.0 -> 1.5 -> 3.6).
##   2. Tối ưu tài nguyên mạnh: bỏ vỏ tường dày ~25-35m, thu gọn thành dải tường bao ~6.8m ôm sát
##      vách hang (giảm ~65-75% tam giác tường & thu hẹp lưới lấy mẫu) trong khi vẫn giữ tường cao 13.5m+,
##      6 tầng ô lục giác 3D, thác mật, rễ cổ thụ và Đại Sảnh Ong Chúa 3 bậc hoàng gia.
##   3. Tích hợp sẵn QueenBee, QueenIntroCam, 1 QuestIntroZone duy nhất ở cửa Phòng 4,
##      QueenIntroCutScene, cùng SpawnPoints/FromExterior/WalkTarget và ExitTransition + ExitCaveCam.
## ==============================================================================

const OUT_DIR := "res://assets/meshes/beehive/interior"
const SCENE_PATH := "res://levels/level1/beehive_interior.tscn"
const CLAY_TEX_PATH := "res://assets/meshes/beehive/tex_hive_clay.png"
const COMB_TEX_PATH := "res://assets/meshes/beehive/tex_hive_comb.png"
const FLOOR_TEX_PATH := "res://assets/meshes/beehive/interior/tex_hive_floor.png"

const SHADER_WALL_ST_PATH := "res://assets/shaders/world/hive_wall_see_through.gdshader"
const SHADER_FLOW_PATH := "res://assets/shaders/world/hive_liquid_flow.gdshader"
const SHADER_POOL_PATH := "res://assets/shaders/world/hive_liquid_pool.gdshader"
const SHADER_BIO_PATH := "res://assets/shaders/world/hive_bio_glow.gdshader"

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const CAMERA_SCENE_PATH := "res://scenes/camera/game_camera.tscn"
const HUD_SCENE_PATH := "res://ui/scenes/hud/hud.tscn"
const BEE_SCENE_PATH := "res://scenes/enemy/moc/bee.tscn"
const QUEEN_BEE_SCENE_PATH := "res://scenes/enemy/moc/queen_bee.tscn"
const QUEST_ZONE_SCENE_PATH := "res://scripts/area/quest_zone.tscn"
const ENEMY_GROUP_SCRIPT := "res://scenes/area/enemy_group.gd"
const TRANSITION_ZONE_SCRIPT := "res://scripts/area/area_transition_zone.gd"
const CUTSCENE_SCRIPT := "res://scripts/cutscene/cutscene.gd"
const CAMERA_FOCUS_STEP_SCRIPT := "res://scripts/cutscene/steps/camera_focus_step.gd"
const BOSS_INTRO_STEP_SCRIPT := "res://scripts/cutscene/steps/boss_intro_step.gd"
const WOOD_SCENE_PATH := "res://levels/level1/wood.tscn"

# Lưới gọn ôm sát hang chữ S + dải tường mỏng ~6.8m (giảm mạnh số ô & tam giác!)
const GRID_X_MIN := -48.0
const GRID_X_MAX := 50.0
const GRID_Z_MIN := -90.0
const GRID_Z_MAX := 76.0
const STEP := 1.25

const Y_T3 := 7.0       # Phòng 1 (Tiền sảnh Cửa hang)
const Y_R2 := 4.5       # Phòng 2 (Kho Mật Tây)
const Y_R3 := 2.0       # Phòng 3 (Phòng Ấu Trùng Đông)
const Y_T1 := 0.0       # Phòng 4 Lòng Đấu Trường Trung Tâm
const Y_SIDE := 1.5     # Phòng 4 Thềm Bậc Cánh Tây & Đông
const Y_THRONE := 3.6   # Phòng 4 Bệ Đài Ngai Ong Chúa Phía Bắc
const R4_Z_SHIFT := -6.0 # Dịch Phòng 4 lên Bắc -6m để đường chữ S rộng thoáng
const WALL_HEIGHT := 13.5
const WALL_OUTER_BAND := 6.8 # Độ dày tối ưu của dải tường bao quanh hang (~6.8m)


func _run() -> void:
	run_build()


static func run_build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var clay_tex := load(CLAY_TEX_PATH) as Texture2D
	var comb_tex := load(COMB_TEX_PATH) as Texture2D
	assert(clay_tex != null and comb_tex != null, "Thiếu tex_hive_clay.png hoặc tex_hive_comb.png")
	var floor_tex := _load_or_generate_floor_texture(FLOOR_TEX_PATH)

	# 1. Lấy mẫu SDF 4 phòng tuyến tính chữ S + cao độ dốc đều 4 tầng + 3 bậc Phòng Ong Chúa
	var nx := int(round((GRID_X_MAX - GRID_X_MIN) / STEP))
	var nz := int(round((GRID_Z_MAX - GRID_Z_MIN) / STEP))

	var walk_sdf: Array[float] = []
	var walk_h: Array[float] = []
	walk_sdf.resize((nx + 1) * (nz + 1))
	walk_h.resize((nx + 1) * (nz + 1))

	for iz in range(nz + 1):
		var z := GRID_Z_MIN + float(iz) * STEP
		for ix in range(nx + 1):
			var x := GRID_X_MIN + float(ix) * STEP
			var idx := iz * (nx + 1) + ix
			walk_sdf[idx] = _eval_walk_sdf(x, z)
			walk_h[idx] = _eval_walk_height(x, z)

	# 2. Trích các vòng biên tường mượt (Marching Squares + Laplacian smoothing)
	var wall_loops := _extract_smooth_wall_loops(nx, nz, walk_sdf, -0.08)
	var col_loops := _extract_smooth_wall_loops(nx, nz, walk_sdf, -0.35)

	# 3. Dựng & lưu các mesh chính (tường bao mỏng tối ưu ~6.8m!)
	var terrain_res := _build_floor_and_tall_walls(nx, nz, walk_sdf, walk_h, floor_tex, clay_tex)
	var floor_mesh := _save_mesh(terrain_res.floor_mesh, OUT_DIR + "/hive_interior_floor.tres")
	var walls_mesh := _save_mesh(terrain_res.walls_mesh, OUT_DIR + "/hive_interior_walls.tres")
	var floor_col_faces: PackedVector3Array = terrain_res.floor_col_faces
	var wall_tri_count: int = int(terrain_res.wall_tri_count)

	var hex_wall_res := _build_horizontal_hex_wall_lining(wall_loops, comb_tex)
	var wall_hex_mesh := _save_mesh(hex_wall_res.hex_mesh, OUT_DIR + "/hive_interior_comb.tres")
	var wall_cocoons_cream := _save_mesh(hex_wall_res.cocoons_cream, OUT_DIR + "/hive_interior_cocoons_gold.tres")
	var wall_cocoons_royal := _save_mesh(hex_wall_res.cocoons_royal, OUT_DIR + "/hive_interior_cocoons_corrupt.tres")

	var roots_mesh := _save_mesh(_build_tall_wall_roots(clay_tex), OUT_DIR + "/hive_interior_roots.tres")
	var honey_pool_mesh := _save_mesh(_build_honey_pools(), OUT_DIR + "/hive_interior_honey.tres")
	var honey_falls_mesh := _save_mesh(_build_honey_falls(), OUT_DIR + "/hive_interior_honey_falls.tres")
	var wall_col_faces := _build_wall_collider_from_loops(col_loops)

	# 4. Lắp ráp Scene BeehiveInterior
	var root := Node3D.new()
	root.name = "BeehiveInterior"

	# --- A. WorldEnvironment (tắt fog_enabled để 3D Editor Orthogonal rõ nét 100%) ---
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.028, 0.017, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.42, 0.32)
	env.ambient_light_energy = 0.84
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_bloom = 0.09
	env.fog_enabled = false
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.12
	world_env.environment = env
	_add(root, world_env, root)

	# Đèn chính dịu ấm (nhóm "sun")
	var sun := DirectionalLight3D.new()
	sun.name = "CavernRimLight"
	sun.add_to_group(&"sun")
	sun.rotation_degrees = Vector3(-52.0, 26.0, 0.0)
	sun.light_color = Color(1.00, 0.86, 0.68)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.directional_shadow_max_distance = 165.0
	_add(root, sun, root)

	# --- B. GameCamera + Player + HUD ---
	var player_packed := load(PLAYER_SCENE_PATH) as PackedScene
	var cam_packed := load(CAMERA_SCENE_PATH) as PackedScene
	var hud_packed := load(HUD_SCENE_PATH) as PackedScene
	var bee_packed := load(BEE_SCENE_PATH) as PackedScene
	var queen_packed := load(QUEEN_BEE_SCENE_PATH) as PackedScene
	var quest_zone_packed := load(QUEST_ZONE_SCENE_PATH) as PackedScene
	assert(
		player_packed != null and cam_packed != null and hud_packed != null \
		and bee_packed != null and queen_packed != null and quest_zone_packed != null,
		"Thiếu scene Player/Camera/HUD/Bee/QueenBee/QuestZone"
	)

	var game_cam := cam_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_cam.name = "GameCamera"
	_add(root, game_cam, root)
	root.set_editable_instance(game_cam, true)

	var default_spawn_pos := Vector3(0.0, Y_T3 + 0.2, 52.2)
	var arrival_spawn_pos := Vector3(0.0, Y_T3 + 0.2, 58.0)
	var player := player_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	player.name = "Player"
	player.position = default_spawn_pos
	_add(root, player, root)

	var init_cam_pos := default_spawn_pos + Vector3(0.0, 21.21, 36.74)
	var cam3d := game_cam.get_node_or_null("Camera3D") as Node3D
	if cam3d != null:
		cam3d.position = init_cam_pos
	var pcam := game_cam.get_node_or_null("PlayerPCamera") as Node3D
	if pcam != null:
		pcam.position = init_cam_pos
		pcam.set(&"follow_target", player)

	var hud := hud_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	hud.name = "HUD"
	_add(root, hud, root)

	# --- C. Môi trường 3D ---
	var env_group := Node3D.new()
	env_group.name = "Environment"
	_add(root, env_group, root)

	var void_plane := MeshInstance3D.new()
	void_plane.name = "SubterraneanVoid"
	var vp_mesh := PlaneMesh.new()
	vp_mesh.size = Vector2(400.0, 400.0)
	void_plane.mesh = vp_mesh
	var vp_mat := StandardMaterial3D.new()
	vp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vp_mat.albedo_color = Color(0.024, 0.014, 0.011)
	void_plane.material_override = vp_mat
	void_plane.position = Vector3(0.0, -3.0, -10.0)
	void_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(env_group, void_plane, root)

	_add_mesh_node(env_group, root, "CavernFloor", floor_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh_node(env_group, root, "CavernPartitionWalls", walls_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(env_group, root, "WallHoneycombCells", wall_hex_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(env_group, root, "WallRoots", roots_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_add_mesh_node(env_group, root, "HoneyPools", honey_pool_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh_node(env_group, root, "HoneyWaterfalls", honey_falls_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh_node(env_group, root, "WallBroodCocoonsCream", wall_cocoons_cream, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh_node(env_group, root, "WallBroodCocoonsRoyal", wall_cocoons_royal, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# --- D. Đúng 8 đèn OmniLight3D chiến lược dọc tuyến đường chữ S ---
	var lights := Node3D.new()
	lights.name = "Lights"
	_add(root, lights, root)

	# Phòng 1 (Tiền sảnh Cao) & hành lang ngoặt Tây xuống Phòng 2
	_add_omni(lights, root, "Room1VestibuleLight", Vector3(0.0, Y_T3 + 7.2, 51.0), Color(1.00, 0.74, 0.34), 3.4, 38.0, 1.05)
	_add_omni(lights, root, "Corridor12Light", Vector3(-23.5, 11.8, 40.5), Color(0.98, 0.70, 0.30), 2.5, 28.0, 1.12)
	# Phòng 2 (Kho Mật Tây) & hành lang băng ngang sang Phòng 3
	_add_omni(lights, root, "Room2WestHoneyLight", Vector3(-24.0, Y_R2 + 7.4, 20.5), Color(1.00, 0.68, 0.22), 3.8, 42.0, 1.02)
	_add_omni(lights, root, "MidPassageLight", Vector3(4.0, 9.75, 13.5), Color(0.98, 0.72, 0.32), 2.6, 32.0, 1.12)
	# Phòng 3 (Phòng Ấu Trùng Đông) & 1 lối duy nhất dẫn vào Đại Sảnh Ong Chúa
	_add_omni(lights, root, "Room3EastBroodLight", Vector3(26.0, Y_R3 + 7.4, 4.5), Color(1.00, 0.80, 0.42), 3.6, 42.0, 1.02)
	_add_omni(lights, root, "RoyalApproachLight", Vector3(6.5, 7.2, -16.0), Color(0.86, 0.56, 0.74), 2.7, 30.0, 1.12)
	# Phòng 4 (Đại Sảnh Ong Chúa rộng 63m × 52m + Bệ Ngai cao +3.6m): Tím trầm + hổ phách tối
	_add_omni(lights, root, "Room4BossArenaLight", Vector3(0.0, Y_T1 + 9.2, -37.5 + R4_Z_SHIFT), Color(0.76, 0.52, 0.88), 3.6, 52.0, 1.00)
	_add_omni(lights, root, "Room4RoyalDaisLight", Vector3(0.0, Y_THRONE + 7.2, -61.5 + R4_Z_SHIFT), Color(0.88, 0.46, 0.98), 4.0, 44.0, 1.00)

	# --- E. Collisions mượt tuyệt đối ---
	var col_body := StaticBody3D.new()
	col_body.name = "Collisions"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	_add(root, col_body, root)

	var floor_shape := ConcavePolygonShape3D.new()
	floor_shape.set_faces(floor_col_faces)
	_add_collider(col_body, root, "FloorCollider", floor_shape, Vector3.ZERO)

	var wall_shape := ConcavePolygonShape3D.new()
	wall_shape.set_faces(wall_col_faces)
	_add_collider(col_body, root, "CavernWallCollider", wall_shape, Vector3.ZERO)

	var south_stop := BoxShape3D.new()
	south_stop.size = Vector3(10.0, 8.0, 1.4)
	var south_stop_col := _add_collider(col_body, root, "SouthExitStopCollider", south_stop, Vector3(0.0, Y_T3 + 3.5, 64.2))

	# --- F. SpawnPoints (kèm WalkTarget để Player bước tiếp vào Tiền sảnh lúc fade sáng!) ---
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	_add(root, spawns, root)
	var from_ext := _add_marker(spawns, root, "FromExterior", arrival_spawn_pos)
	_add_marker(from_ext, root, "WalkTarget", default_spawn_pos - arrival_spawn_pos)
	_add_marker(spawns, root, "Default", default_spawn_pos)

	# --- G. Portals (ExitTransition có cutscene bước ra + ExitCaveCam) ---
	var portals := Node3D.new()
	portals.name = "Portals"
	_add(root, portals, root)

	var exit_zone := Area3D.new()
	exit_zone.name = "ExitTransition"
	exit_zone.position = Vector3(0.0, Y_T3, 61.2)
	exit_zone.collision_layer = 0
	exit_zone.collision_mask = 2
	exit_zone.monitoring = true
	exit_zone.monitorable = false
	exit_zone.set_script(load(TRANSITION_ZONE_SCRIPT))
	exit_zone.set(&"target_scene_path", WOOD_SCENE_PATH)
	exit_zone.set(&"target_spawn_id", "FromBeehive")
	exit_zone.set(&"trigger_cooldown", 1.0)
	exit_zone.set(&"play_transition_cutscene", true)
	exit_zone.set(&"walk_speed_scale", 0.72)
	exit_zone.set(&"walk_duration", 0.9)
	exit_zone.set(&"fade_delay", 0.25)
	exit_zone.set(&"fade_out_time", 0.45)
	exit_zone.set(&"fade_in_time", 0.50)
	_add(portals, exit_zone, root)

	var exit_box := BoxShape3D.new()
	exit_box.size = Vector3(5.6, 3.6, 2.4)
	_add_collider(exit_zone, root, "CollisionShape3D", exit_box, Vector3(0.0, 1.8, 0.0))

	var exit_walk_target := _add_marker(exit_zone, root, "ExitWalkTarget", Vector3(0.0, 0.2, 2.8))

	var exit_cam := PhantomCamera3D.new()
	exit_cam.name = "ExitCaveCam"
	exit_cam.top_level = true
	exit_cam.rotation_degrees = Vector3(-26.0, 0.0, 0.0)
	exit_cam.position = exit_zone.position + Vector3(0.0, 11.5, 20.5)
	exit_cam.follow_mode = PhantomCamera3D.FollowMode.SIMPLE
	exit_cam.follow_offset = Vector3(0.0, 11.5, 20.5)
	var exit_tween := PhantomCameraTween.new()
	exit_tween.duration = 0.85
	exit_tween.transition = PhantomCameraTween.TransitionType.CUBIC
	exit_cam.tween_resource = exit_tween
	_add(game_cam, exit_cam, root)
	exit_cam.follow_target = exit_zone

	exit_zone.set(&"focus_camera", exit_cam)
	exit_zone.set(&"walk_target", exit_walk_target)
	exit_zone.set(&"disable_collider_on_walk", south_stop_col)

	# --- H. GameplayMarkers (QueenBossSpawn đặt ngay trên Bệ Đài Ngai Ong Chúa cao +3.6m!) ---
	var markers := Node3D.new()
	markers.name = "GameplayMarkers"
	_add(root, markers, root)

	var queen_spawn_pos := Vector3(0.0, Y_THRONE + 0.5, -61.5 + R4_Z_SHIFT)
	var arena_center_pos := Vector3(0.0, Y_T1 + 0.5, -39.5 + R4_Z_SHIFT)
	_add_marker(markers, root, "QueenBossSpawn", queen_spawn_pos)
	var arena_center_marker := _add_marker(markers, root, "BossArenaCenter", arena_center_pos)
	_add_marker(markers, root, "LootSpotWest", Vector3(-31.0, Y_R2 + 0.5, 20.5))
	_add_marker(markers, root, "LootSpotEast", Vector3(33.0, Y_R3 + 0.5, 4.5))

	# --- I. 4 nhóm Ong (11 con) dọc tuyến đường chữ S + Mini-boss QueenBee ---
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	_add(root, enemies, root)
	var eg_script := load(ENEMY_GROUP_SCRIPT)

	var g1 := _add_enemy_group(enemies, root, eg_script, "Room1VestibuleScouts", Vector3(0.0, Y_T3, 46.2), "moc.hive.room1_scouts_cleared")
	_add_bee(g1, root, bee_packed, "ScoutBee1", Vector3(-4.2, 0.9, 0.8))
	_add_bee(g1, root, bee_packed, "ScoutBee2", Vector3(4.2, 0.9, -0.6))

	var g2 := _add_enemy_group(enemies, root, eg_script, "Room2WestHoneyGuards", Vector3(-24.0, Y_R2, 20.5), "moc.hive.room2_honey_cleared")
	_add_bee(g2, root, bee_packed, "HoneyGuard1", Vector3(-2.8, 0.9, 2.6))
	_add_bee(g2, root, bee_packed, "HoneyGuard2", Vector3(3.0, 0.9, 0.5))
	_add_bee(g2, root, bee_packed, "HoneyGuard3", Vector3(-0.6, 0.9, -3.2))

	var g3 := _add_enemy_group(enemies, root, eg_script, "Room3EastBroodSwarm", Vector3(26.0, Y_R3, 4.5), "moc.hive.room3_brood_cleared")
	_add_bee(g3, root, bee_packed, "BroodBee1", Vector3(-2.6, 0.9, 2.4))
	_add_bee(g3, root, bee_packed, "BroodBee2", Vector3(2.8, 0.9, -0.6))
	_add_bee(g3, root, bee_packed, "BroodBee3", Vector3(-0.5, 0.9, -3.0))

	var g4 := _add_enemy_group(enemies, root, eg_script, "Room4SanctumVanguard", Vector3(0.0, Y_T1, -31.0 + R4_Z_SHIFT), "moc.hive.room4_vanguard_cleared")
	_add_bee(g4, root, bee_packed, "VanguardBee1", Vector3(-7.0, 0.9, 1.5))
	_add_bee(g4, root, bee_packed, "VanguardBee2", Vector3(7.0, 0.9, 1.5))
	_add_bee(g4, root, bee_packed, "VanguardBee3", Vector3(0.0, 0.9, -3.5))

	var queen_bee := queen_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	queen_bee.name = "QueenBee"
	queen_bee.position = queen_spawn_pos
	queen_bee.set(&"wait_for_intro", true)
	queen_bee.set(&"intro_done_flag", "moc.hive.queen_intro")
	_add(enemies, queen_bee, root)

	# --- J. Camera Intro Boss + 1 QuestIntroZone duy nhất ở cửa Phòng 4 + QueenIntroCutScene ---
	var queen_cam := PhantomCamera3D.new()
	queen_cam.name = "QueenIntroCam"
	queen_cam.top_level = true
	queen_cam.rotation_degrees = Vector3(-25.0, 0.0, 0.0)
	queen_cam.position = queen_spawn_pos + Vector3(0.0, 9.0, 17.0)
	queen_cam.follow_mode = PhantomCamera3D.FollowMode.SIMPLE
	queen_cam.follow_offset = Vector3(0.0, 9.0, 17.0)
	var queen_tween := PhantomCameraTween.new()
	queen_tween.duration = 1.0
	queen_tween.transition = PhantomCameraTween.TransitionType.CUBIC
	queen_cam.tween_resource = queen_tween
	_add(game_cam, queen_cam, root)
	queen_cam.follow_target = queen_bee

	var intro_zone := quest_zone_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	intro_zone.name = "QuestIntroZone"
	intro_zone.position = Vector3(0.0, Y_T1, -28.0)
	intro_zone.set(&"flag", "moc.hive.queen_intro")
	_add(root, intro_zone, root)
	var intro_box := BoxShape3D.new()
	intro_box.size = Vector3(13.0, 6.0, 3.2)
	_add_collider(intro_zone, root, "CollisionShape3D", intro_box, Vector3(0.0, 3.15, 0.0))

	var intro_cutscene := Node.new()
	intro_cutscene.name = "QueenIntroCutScene"
	intro_cutscene.set_script(load(CUTSCENE_SCRIPT))
	intro_cutscene.set(&"trigger_flag", "moc.hive.queen_intro")
	_add(root, intro_cutscene, root)

	var step_focus := Node.new()
	step_focus.name = "FocusQueen"
	step_focus.set_script(load(CAMERA_FOCUS_STEP_SCRIPT))
	_add(intro_cutscene, step_focus, root)
	step_focus.set(&"pcam", queen_cam)

	var step_reveal := Node.new()
	step_reveal.name = "QueenRevealDescend"
	step_reveal.set_script(load(BOSS_INTRO_STEP_SCRIPT))
	_add(intro_cutscene, step_reveal, root)
	step_reveal.set(&"boss", queen_bee)
	step_reveal.set(&"landing_point", arena_center_marker)

	var step_return := Node.new()
	step_return.name = "ReturnToPlayer"
	step_return.set_script(load(CAMERA_FOCUS_STEP_SCRIPT))
	_add(intro_cutscene, step_return, root)

	# 5. Lưu Scene & bảo vệ sạch override thừa
	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	assert(pack_err == OK, "pack() thất bại: %d" % pack_err)
	var save_err := ResourceSaver.save(packed, SCENE_PATH)
	assert(save_err == OK, "Lưu scene thất bại: %d" % save_err)
	_strip_noise_emitter_override(SCENE_PATH)

	print("BeehiveInterior v5 (Linear S-Curve + Slim Walls): %s | floor_tris=%d wall_tris=%d wall_hex_cells=%d wall_col_tris=%d" % [
		SCENE_PATH, floor_col_faces.size() / 3, wall_tri_count, hex_wall_res.cell_count, wall_col_faces.size() / 3
	])
	root.free()


# ==============================================================================
# 1. TOÁN HỌC 4 PHÒNG TUYẾN TÍNH CHỮ S + 1 LỐI DUY NHẤT VÀO PHÒNG ONG CHÚA 3 BẬC
# ==============================================================================

static func _eval_walk_sdf(x: float, z: float) -> float:
	# Phòng 1 (Tiền Sảnh Cửa Hang, y=7.0) + hành lang miệng hang phía Nam
	var d_r1 := _sd_ellipse(x, z, 0.0, 52.0, 13.5, 9.5)
	var d_gate := _sd_capsule(x, z, 0.0, 57.0, 0.0, 64.2, 3.8)
	var d_room1 := _smin(d_r1, d_gate, 2.2)

	# Hành lang 1 -> 2: ngoặt sang Tây đi xuống Phòng 2 (y=7.0 -> 4.5)
	var d_t12 := _smin(
		_sd_capsule(x, z, -11.0, 49.5, -25.0, 42.5, 3.8),
		_sd_capsule(x, z, -25.0, 42.5, -26.0, 30.5, 3.8),
		2.4
	)

	# Phòng 2 (Kho Mật Tây, y=4.5)
	var d_room2 := _sd_ellipse(x, z, -24.0, 20.5, 14.0, 11.5)

	# Hành lang 2 -> 3: băng chéo sang Đông xuống Phòng 3 (y=4.5 -> 2.0)
	var d_t23 := _smin(
		_sd_capsule(x, z, -12.0, 16.5, 4.0, 13.5, 3.8),
		_sd_capsule(x, z, 4.0, 13.5, 18.0, 10.0, 3.8),
		2.4
	)

	# Phòng 3 (Phòng Ấu Trùng Đông, y=2.0)
	var d_room3 := _sd_ellipse(x, z, 26.0, 4.5, 14.0, 11.5)

	# Hành lang 3 -> 4: LỐI VÀO DUY NHẤT ngoặt từ Phòng 3 về trục giữa x=0 tiến thẳng vào Phòng Ong Chúa (y=2.0 -> 0.0)
	var d_t34_ab := _smin(
		_sd_capsule(x, z, 21.0, -5.0, 8.0, -14.5, 3.9),
		_sd_capsule(x, z, 8.0, -14.5, 0.0, -23.5, 4.0),
		2.4
	)
	var d_t34 := _smin(
		d_t34_ab,
		_sd_capsule(x, z, 0.0, -23.5, 0.0, -30.5, 4.2),
		2.4
	)

	# Phòng 4 (Đại Sảnh Ong Chúa MỞ RỘNG ~63m × 52m + Hốc Ngai Bắc đồ sộ!)
	var d_boss := _sd_ellipse(x, z, 0.0, -45.5 + R4_Z_SHIFT, 31.5, 25.5)
	var d_throne_niche := _sd_ellipse(x, z, 0.0, -68.0 + R4_Z_SHIFT, 13.5, 6.0)
	var d_room4 := _smin(d_boss, d_throne_niche, 3.0)

	var d := _smin(d_room1, d_t12, 2.2)
	d = _smin(d, d_room2, 2.2)
	d = _smin(d, d_t23, 2.2)
	d = _smin(d, d_room3, 2.2)
	d = _smin(d, d_t34, 2.4)
	d = _smin(d, d_room4, 2.6)

	var wob := (_fbm2(x * 0.075 + 2.3, z * 0.075 - 1.9) - 0.5) * 0.95
	return d + wob


## Cao độ đi bộ liên tục toàn hang (4 tầng dốc đều 7.0 -> 4.5 -> 2.0 -> 0.0 + 3 cao độ hoàng gia Phòng 4!)
static func _eval_walk_height(x: float, z: float) -> float:
	var sum_w := 0.0
	var sum_h := 0.0

	# 1. Phòng 1 (y = 7.0)
	var d1 := minf(_sd_ellipse(x, z, 0.0, 52.0, 13.5, 9.5), _sd_capsule(x, z, 0.0, 57.0, 0.0, 64.2, 3.8))
	var w1 := _region_weight(d1)
	sum_w += w1; sum_h += w1 * Y_T3

	# 2. Dốc 1 -> 2 (Tây, 7.0 -> 4.5)
	var r12 := _polyline_ramp_eval(x, z, Vector2(-11.0, 49.5), Vector2(-25.0, 42.5), Vector2(-26.0, 30.5), 3.8, Y_T3, Y_R2)
	var w12 := _region_weight(r12.x)
	sum_w += w12; sum_h += w12 * r12.y

	# 3. Phòng 2 Kho Mật Tây (y = 4.5)
	var d2 := _sd_ellipse(x, z, -24.0, 20.5, 14.0, 11.5)
	var w2 := _region_weight(d2)
	sum_w += w2; sum_h += w2 * Y_R2

	# 4. Dốc 2 -> 3 (Ngang sang Đông, 4.5 -> 2.0)
	var r23 := _polyline_ramp_eval(x, z, Vector2(-12.0, 16.5), Vector2(4.0, 13.5), Vector2(18.0, 10.0), 3.8, Y_R2, Y_R3)
	var w23 := _region_weight(r23.x)
	sum_w += w23; sum_h += w23 * r23.y

	# 5. Phòng 3 Phòng Ấu Trùng Đông (y = 2.0)
	var d3 := _sd_ellipse(x, z, 26.0, 4.5, 14.0, 11.5)
	var w3 := _region_weight(d3)
	sum_w += w3; sum_h += w3 * Y_R3

	# 6. Dốc 3 -> 4 (Lối duy nhất vào giữa Phòng 4, 2.0 -> 0.0) + cổ lối thẳng phẳng y=0.0
	var r34 := _polyline_ramp_eval(x, z, Vector2(21.0, -5.0), Vector2(8.0, -14.5), Vector2(0.0, -24.5), 4.0, Y_R3, Y_T1)
	var w34 := _region_weight(r34.x)
	sum_w += w34; sum_h += w34 * r34.y

	var d_neck := _sd_capsule(x, z, 0.0, -23.5, 0.0, -30.5, 4.2)
	var w_neck := _region_weight(d_neck)
	sum_w += w_neck; sum_h += w_neck * Y_T1

	# 7. Phòng 4 Đại Sảnh Ong Chúa (phân 3 cao độ hoàng gia: 0.0m -> 1.5m -> 3.6m!)
	var d4 := minf(
		_sd_ellipse(x, z, 0.0, -45.5 + R4_Z_SHIFT, 31.5, 25.5),
		_sd_ellipse(x, z, 0.0, -68.0 + R4_Z_SHIFT, 13.5, 6.0)
	)
	var w4 := _region_weight(d4)
	var h4 := _eval_room4_tiered_height(x, z)
	sum_w += w4; sum_h += w4 * h4

	if sum_w <= 0.00001:
		return Y_R2
	return sum_h / sum_w


## Phân tầng 3 cao độ bên trong Đại Sảnh Ong Chúa (Phòng 4):
##   - Lòng đấu trường trung tâm (y = 0.0m): rộng phẳng ~34m × 28m
##   - 2 Hành lang thềm bậc cánh Tây & Đông (y = +1.5m): ôm 2 cánh phòng, nối xuống lòng sàn bằng 2 dốc thoải
##   - Bệ Đài Ngai Ong Chúa phía Bắc (y = +3.6m): cao rõ rệt +3.6m, nối với 2 thềm cánh bằng 2 dốc cong thoải!
static func _eval_room4_tiered_height(x: float, z: float) -> float:
	var ax := absf(x)
	var zr := z - R4_Z_SHIFT

	# 1) Thềm bậc cánh Tây & Đông (y = +1.5m) ôm 2 bên rìa phòng (|x| > 18.5, zr ∈ [-56, -28])
	var side_x := smoothstep(16.2, 20.8, ax)
	var side_z := smoothstep(-24.5, -31.5, -zr) * smoothstep(-60.0, -52.5, zr)
	var side_h := side_x * side_z * Y_SIDE

	# 2) Bệ Đài Ngai Ong Chúa phía Bắc (y = +3.6m, x ∈ [-14, +14], zr ∈ [-74, -55.5])
	var dais_ell := _sd_ellipse(x, zr, 0.0, -64.5, 14.5, 9.2)
	var dais_front_mask := 1.0 - smoothstep(-0.8, 2.2, dais_ell)

	# 3) 2 Dốc Sáp Cong Hoàng Gia 2 Bên Cánh nối Thềm Bậc lên Bệ Ngai
	var r_wing := _polyline_ramp_eval(
		ax, zr,
		Vector2(23.0, -45.5),
		Vector2(21.5, -55.5),
		Vector2(12.2, -61.8),
		4.2,
		Y_SIDE,
		Y_THRONE
	)
	var wing_mask := 1.0 - smoothstep(-0.6, 2.2, r_wing.x)

	# 4) 2 Dốc Thoải Vào Thềm Bậc từ Lòng Đấu Trường
	var r_low := _polyline_ramp_eval(
		ax, zr,
		Vector2(13.5, -34.0),
		Vector2(18.5, -39.0),
		Vector2(23.0, -44.5),
		4.0,
		Y_T1,
		Y_SIDE
	)
	var low_mask := 1.0 - smoothstep(-0.6, 2.0, r_low.x)

	var h := side_h
	h = maxf(h, low_mask * r_low.y)
	h = lerpf(h, r_wing.y, wing_mask)
	h = maxf(h, dais_front_mask * Y_THRONE)
	return h


static func _classify_room(x: float, z: float) -> int:
	if z < -22.5:
		return 4
	if z > 36.5:
		return 1
	if x < 4.0:
		return 2
	return 3


# ==============================================================================
# 2. SÀN 4 PHÒNG + TƯỜNG CAO 13.5m–16.5m VỚI VIỀN MỎNG TỐI ƯU (~6.8m)
# ==============================================================================

static func _build_floor_and_tall_walls(
	nx: int, nz: int,
	walk_sdf: Array[float], walk_h: Array[float],
	floor_tex: Texture2D, clay_tex: Texture2D
) -> Dictionary:
	var st_floor := SurfaceTool.new()
	st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_walls := SurfaceTool.new()
	st_walls.begin(Mesh.PRIMITIVE_TRIANGLES)

	var floor_col_faces := PackedVector3Array()
	var wall_tri_count := 0

	var v_pos: Array[Vector3] = []
	var v_col: Array[Color] = []
	var v_is_floor: Array[bool] = []
	v_pos.resize((nx + 1) * (nz + 1))
	v_col.resize((nx + 1) * (nz + 1))
	v_is_floor.resize((nx + 1) * (nz + 1))

	for iz in range(nz + 1):
		var z := GRID_Z_MIN + float(iz) * STEP
		for ix in range(nx + 1):
			var x := GRID_X_MIN + float(ix) * STEP
			var idx := iz * (nx + 1) + ix
			var ws := walk_sdf[idx]
			var wh := walk_h[idx]
			var nval := _fbm2(x * 0.12, z * 0.12)
			var room_id := _classify_room(x, z)

			if ws <= 0.28:
				v_is_floor[idx] = true
				v_pos[idx] = Vector3(x, wh, z)

				var tint := Color(0.96, 0.84, 0.64)
				if room_id == 2:
					tint = Color(1.06, 0.88, 0.56)
				elif room_id == 3:
					tint = Color(1.02, 0.88, 0.66)
				elif room_id == 4:
					if wh > 2.6:
						tint = Color(0.90, 0.66, 0.94).lerp(Color(1.00, 0.80, 0.56), nval * 0.35)
					elif wh > 0.75:
						tint = Color(0.76, 0.58, 0.72)
					else:
						tint = Color(0.64, 0.48, 0.58).lerp(Color(0.74, 0.56, 0.48), nval * 0.35)

				var ao := 1.0 - smoothstep(-2.0, 0.28, ws) * 0.32
				var vvar := 0.92 + nval * 0.16
				v_col[idx] = Color(tint.r * ao * vvar, tint.g * ao * vvar, tint.b * ao * vvar)
			else:
				# TƯỜNG CAO 13.5m–16.5m NHƯNG VIỀN NGOÀI GỌN ~6.8m ÔM SÁT VÁCH HANG (TỐI ƯU LƯỚI!)
				v_is_floor[idx] = false
				var rise_t := clampf((ws - 0.28) / 1.85, 0.0, 1.0)
				var target_top := maxf(wh + WALL_HEIGHT, 16.5) + (nval - 0.5) * 1.4
				# Giữ đỉnh vách dày chắc từ ws=2.1..4.9m rồi vát tối gọn vào nền hang ở 4.9..6.8m
				var outer_fade := smoothstep(4.9, WALL_OUTER_BAND, ws)
				var wy := lerpf(wh, target_top, _smoothstep_val(rise_t)) - outer_fade * 6.5
				v_pos[idx] = Vector3(x, wy, z)

				var upper_dark := lerpf(0.86, 0.54, smoothstep(0.45, 1.0, rise_t)) * (1.0 - outer_fade * 0.92)
				var wcol := Color(upper_dark * 0.82, upper_dark * 0.56, upper_dark * 0.34)
				if room_id == 4:
					wcol = Color(upper_dark * 0.52, upper_dark * 0.34, upper_dark * 0.48)
				v_col[idx] = wcol

	for iz in range(nz):
		for ix in range(nx):
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (nx + 1)
			var i11 := i01 + 1

			# Chỉ dựng hình trong dải tường mỏng WALL_OUTER_BAND quanh các phòng & hành lang!
			var min_ws := minf(minf(walk_sdf[i00], walk_sdf[i10]), minf(walk_sdf[i01], walk_sdf[i11]))
			if min_ws > WALL_OUTER_BAND:
				continue

			var p00 := v_pos[i00]; var p10 := v_pos[i10]
			var p01 := v_pos[i01]; var p11 := v_pos[i11]
			var c00 := v_col[i00]; var c10 := v_col[i10]
			var c01 := v_col[i01]; var c11 := v_col[i11]

			var floor_cnt := int(v_is_floor[i00]) + int(v_is_floor[i10]) + int(v_is_floor[i01]) + int(v_is_floor[i11])
			if floor_cnt >= 3:
				var uv00 := Vector2(p00.x * 0.16, p00.z * 0.16)
				var uv10 := Vector2(p10.x * 0.16, p10.z * 0.16)
				var uv01 := Vector2(p01.x * 0.16, p01.z * 0.16)
				var uv11 := Vector2(p11.x * 0.16, p11.z * 0.16)
				_emit_tri_facing(st_floor, p00, p10, p11, c00, c10, c11, uv00, uv10, uv11, Vector3.UP)
				_emit_tri_facing(st_floor, p00, p11, p01, c00, c11, c01, uv00, uv11, uv01, Vector3.UP)
				_append_col_tri_up(floor_col_faces, p00, p10, p11)
				_append_col_tri_up(floor_col_faces, p00, p11, p01)
			else:
				var wuv00 := Vector2(p00.x * 0.11, p00.z * 0.11)
				var wuv10 := Vector2(p10.x * 0.11, p10.z * 0.11)
				var wuv01 := Vector2(p01.x * 0.11, p01.z * 0.11)
				var wuv11 := Vector2(p11.x * 0.11, p11.z * 0.11)
				_emit_tri_facing(st_walls, p00, p10, p11, c00, c10, c11, wuv00, wuv10, wuv11, Vector3.UP)
				_emit_tri_facing(st_walls, p00, p11, p01, c00, c11, c01, wuv00, wuv11, wuv01, Vector3.UP)
				wall_tri_count += 2

	st_floor.generate_normals()
	var floor_mesh := st_floor.commit()
	floor_mesh.surface_set_material(0, _make_pixel_std_mat(floor_tex, Color(1.0, 0.96, 0.90), 0.88, true))

	st_walls.generate_normals()
	var walls_mesh := st_walls.commit()
	walls_mesh.surface_set_material(0, _make_see_through_wall_mat(clay_tex, Color(0.92, 0.82, 0.72), 0.92))

	return {
		"floor_mesh": floor_mesh,
		"walls_mesh": walls_mesh,
		"floor_col_faces": floor_col_faces,
		"wall_tri_count": wall_tri_count,
	}


# ==============================================================================
# 3. 6 HÀNG Ô LỤC GIÁC 3D NGANG TRÊN TƯỜNG CAO (0.85m -> ~9.5m) + VÁCH TRƯỚC BỆ NGAI ONG CHÚA!
# ==============================================================================

static func _build_horizontal_hex_wall_lining(wall_loops: Array, comb_tex: Texture2D) -> Dictionary:
	var st_hex := SurfaceTool.new()
	st_hex.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_cocoon_cream := SurfaceTool.new()
	st_cocoon_cream.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_cocoon_royal := SurfaceTool.new()
	st_cocoon_royal.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hex_r := 0.96           # Ô lục giác lớn sắc nét (~1.92m cao)
	var dx_step := hex_r * 1.72
	var dy_step := hex_r * 1.48 # ~1.42m mỗi hàng
	var num_rows := 6           # 6 hàng so le nhau: phủ từ 0.85m lên tới ~9.4m! (trên 9.4m chuyển sang vòm đất sẫm!)
	var cell_count := 0

	for loop in wall_loops:
		var pts: Array[Vector2] = loop["points"]
		var closed: bool = loop["closed"]
		if pts.size() < 3:
			continue

		var cum_s: Array[float] = [0.0]
		var seg_cnt := pts.size() if closed else (pts.size() - 1)
		for i in range(seg_cnt):
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			cum_s.append(cum_s[i] + a.distance_to(b))
		var total_len: float = cum_s[cum_s.size() - 1]
		if total_len < dx_step * 1.5:
			continue

		var cols := int(floorf(total_len / dx_step))
		if cols < 2:
			continue
		var actual_dx := total_len / float(cols)

		for row in range(num_rows):
			var y_rel := 0.95 + float(row) * dy_step
			var s_offset := (actual_dx * 0.5) if (row % 2 == 1) else 0.0

			for col in range(cols):
				var s := fmod(float(col) * actual_dx + s_offset, total_len)
				var samp := _sample_polyline(pts, cum_s, closed, s)
				var p2: Vector2 = samp["pos"]
				var t2: Vector2 = samp["tan"]

				var n2 := Vector2(-t2.y, t2.x).normalized()
				if _eval_walk_sdf(p2.x - n2.x * 0.4, p2.y - n2.y * 0.4) < _eval_walk_sdf(p2.x + n2.x * 0.4, p2.y + n2.y * 0.4):
					n2 = -n2

				# Chừa khe gọn ở cổng thoát phía Nam
				if p2.y > 63.0 and absf(p2.x) < 4.5:
					continue

				var base_y := _eval_walk_height(p2.x, p2.y)
				var room_id := _classify_room(p2.x, p2.y)
				var rnd := _hash2(p2.x * 1.7 + float(row) * 11.3, p2.y * 1.7 + float(col) * 5.9)

				# Ở hàng trên cùng (row 5), tạo viền nhấp nhô hữu cơ (bỏ ngẫu nhiên ~30% ô để chuyển mềm sang vòm đất sét!)
				if row == num_rows - 1 and rnd < 0.30:
					continue

				# Ngai Ong Chúa chạm khắc đồ sộ vào tường Bắc sau Bệ Đài (+3.6m)
				var is_royal_throne := (room_id == 4 and absf(p2.x) < 12.0 and p2.y < (-66.0 + R4_Z_SHIFT))

				var wax_col := Color(0.98, 0.72, 0.30)
				if room_id == 2:
					wax_col = Color(1.06, 0.74, 0.24)
				elif room_id == 3:
					wax_col = Color(0.96, 0.76, 0.38)
				elif room_id == 4:
					wax_col = Color(0.66, 0.44, 0.72) if is_royal_throne else Color(0.46, 0.34, 0.44)

				# Hàng càng lên cao sẫm nhẹ dần để hòa mượt với vòm hang phía trên
				var height_shade := lerpf(1.0, 0.72, float(row) / float(num_rows))
				wax_col *= height_shade

				var cell_type := 0
				if room_id == 2:
					if rnd > 0.46: cell_type = 1
				elif room_id == 3:
					if rnd > 0.48: cell_type = 2
					elif rnd > 0.32: cell_type = 1
				elif room_id == 4:
					if is_royal_throne and rnd > 0.40: cell_type = 2
					elif rnd > 0.72: cell_type = 1
				else:
					if rnd > 0.66: cell_type = 1

				var wall_origin := Vector3(p2.x, base_y + y_rel, p2.y) - Vector3(n2.x, 0.0, n2.y) * 0.25
				var right3 := Vector3(t2.x, 0.0, t2.y).normalized()
				var up3 := Vector3.UP
				var front3 := Vector3(n2.x, 0.0, n2.y).normalized()
				if right3.cross(up3).dot(front3) < 0.0:
					right3 = -right3

				var cell_scale := (1.16 if is_royal_throne else (0.94 + rnd * 0.10))
				var r_use := hex_r * 0.96 * cell_scale
				_emit_wall_hex_pocket(st_hex, wall_origin, right3, up3, front3, r_use, wax_col * (0.86 + rnd * 0.28), cell_type, room_id == 4)
				cell_count += 1

				# Kén ấu trùng phát sáng nhô ngang ra từ ô lục giác trên tường (Phòng 3 & Ngai Ong Chúa)
				if cell_type == 2 and row <= 3 and rnd > 0.62:
					var egg_base := wall_origin - front3 * 0.22
					if room_id == 4:
						_emit_wall_cocoon(st_cocoon_royal, egg_base, right3, up3, front3, r_use * 0.46, 0.85, Color(0.88, 0.62, 1.0))
					else:
						_emit_wall_cocoon(st_cocoon_cream, egg_base, right3, up3, front3, r_use * 0.46, 0.82, Color(1.00, 0.90, 0.64))

	# --- Ốp thêm 2 hàng ô lục giác hoàng gia nổi rõ ngay trên MẶT VÁCH TRƯỚC của Bệ Đài Ngai Ong Chúa (+3.6m -> 0.0m)! ---
	var dais_cols := 15
	for row in range(2):
		var y_d := 0.90 + float(row) * 1.42
		var row_push := 1.10 if row == 0 else 0.45 # Bám đúng độ nghiêng mặt dốc trước bệ đài!
		for ci in range(dais_cols):
			var u := (float(ci) + (0.5 if row == 1 else 0.0)) / float(dais_cols)
			var ang := lerpf(0.28 * PI, 0.72 * PI, u)
			var rx_d := 14.8 + row_push
			var rz_d := 9.8 + row_push
			var dx := cos(ang) * rx_d
			var dz := sin(ang) * rz_d
			var pos := Vector3(dx, y_d, -64.5 + R4_Z_SHIFT + dz)
			var front3 := Vector3(dx / rx_d, 0.0, dz / rz_d).normalized()
			var up3 := Vector3.UP
			var right3 := up3.cross(front3).normalized()
			var rnd := _hash2(float(ci) * 4.3, float(row) * 9.1)
			var ctype := 1 if rnd > 0.55 else 0
			var royal_col := Color(0.76, 0.48, 0.80) * (0.90 + rnd * 0.20)
			_emit_wall_hex_pocket(st_hex, pos, right3, up3, front3, 0.84, royal_col, ctype, true)
			cell_count += 1

	st_hex.generate_normals()
	var hex_mesh := st_hex.commit()
	hex_mesh.surface_set_material(0, _make_see_through_wall_mat(comb_tex, Color(1.0, 0.94, 0.82), 0.58))

	st_cocoon_cream.generate_normals()
	var c_cream := st_cocoon_cream.commit()
	var mat_cream := ShaderMaterial.new()
	mat_cream.shader = load(SHADER_BIO_PATH)
	mat_cream.set_shader_parameter(&"base_color", Color(0.92, 0.78, 0.46))
	mat_cream.set_shader_parameter(&"glow_color", Color(1.00, 0.84, 0.42))
	mat_cream.set_shader_parameter(&"pulse_speed", 1.35)
	mat_cream.set_shader_parameter(&"min_emission", 0.14)
	mat_cream.set_shader_parameter(&"max_emission", 0.42)
	c_cream.surface_set_material(0, mat_cream)

	st_cocoon_royal.generate_normals()
	var c_royal := st_cocoon_royal.commit()
	var mat_royal := ShaderMaterial.new()
	mat_royal.shader = load(SHADER_BIO_PATH)
	mat_royal.set_shader_parameter(&"base_color", Color(0.68, 0.44, 0.86))
	mat_royal.set_shader_parameter(&"glow_color", Color(0.84, 0.46, 1.00))
	mat_royal.set_shader_parameter(&"pulse_speed", 1.8)
	mat_royal.set_shader_parameter(&"min_emission", 0.18)
	mat_royal.set_shader_parameter(&"max_emission", 0.52)
	c_royal.surface_set_material(0, mat_royal)

	return {
		"hex_mesh": hex_mesh,
		"cocoons_cream": c_cream,
		"cocoons_royal": c_royal,
		"cell_count": cell_count,
	}


static func _emit_wall_hex_pocket(
	st: SurfaceTool, origin: Vector3, right: Vector3, up: Vector3, front: Vector3,
	r: float, wax_col: Color, cell_type: int, is_boss_room: bool
) -> void:
	var outer_back: Array[Vector3] = []
	var outer_rim: Array[Vector3] = []
	var inner_rim: Array[Vector3] = []
	var inner_back: Array[Vector3] = []

	var rim_r := r * 0.99
	var hole_r := r * 0.68
	var protrude := 0.28
	var depth := 0.54 if cell_type == 0 else (0.16 if cell_type == 1 else 0.24)

	for i in range(6):
		var a := float(i) * TAU / 6.0 + PI / 6.0
		var dir2 := right * cos(a) + up * sin(a)
		outer_back.append(origin + dir2 * (rim_r * 1.02) - front * 0.35)
		outer_rim.append(origin + dir2 * rim_r + front * protrude)
		inner_rim.append(origin + dir2 * hole_r + front * (protrude - 0.04))
		inner_back.append(origin + dir2 * (hole_r * 0.86) - front * depth)

	var col_rim := wax_col * 1.14
	var col_side := wax_col * 0.78
	var col_cavity := Color(0.07, 0.035, 0.02)
	if cell_type == 1:
		col_cavity = Color(0.92, 0.56, 0.08) if not is_boss_room else Color(0.68, 0.36, 0.58)
	elif cell_type == 2:
		col_cavity = Color(0.76, 0.58, 0.32) if not is_boss_room else Color(0.46, 0.24, 0.56)

	var back_center := origin - front * depth
	if cell_type == 2:
		back_center = origin + front * 0.06

	for i in range(6):
		var ni := (i + 1) % 6
		var mid_dir := ((outer_rim[i] + outer_rim[ni]) * 0.5 - (origin + front * protrude)).normalized()

		_emit_tri_facing(st, outer_back[i], outer_back[ni], outer_rim[ni], col_side, col_side, col_rim, Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.4, 0.3), mid_dir)
		_emit_tri_facing(st, outer_back[i], outer_rim[ni], outer_rim[i], col_side, col_rim, col_rim, Vector2(0.0, 0.0), Vector2(0.4, 0.3), Vector2(0.0, 0.3), mid_dir)
		_emit_tri_facing(st, outer_rim[i], outer_rim[ni], inner_rim[ni], col_rim, col_rim, col_rim, Vector2(0.1, 0.1), Vector2(0.5, 0.1), Vector2(0.4, 0.3), front)
		_emit_tri_facing(st, outer_rim[i], inner_rim[ni], inner_rim[i], col_rim, col_rim, col_rim, Vector2(0.1, 0.1), Vector2(0.4, 0.3), Vector2(0.2, 0.3), front)

		var in_dir := -mid_dir
		_emit_tri_facing(st, inner_rim[i], inner_rim[ni], inner_back[ni], wax_col * 0.55, wax_col * 0.55, col_cavity, Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.3), in_dir)
		_emit_tri_facing(st, inner_rim[i], inner_back[ni], inner_back[i], wax_col * 0.55, col_cavity, col_cavity, Vector2(0.0, 0.0), Vector2(0.3, 0.3), Vector2(0.0, 0.3), in_dir)
		_emit_tri_facing(st, back_center, inner_back[i], inner_back[ni], col_cavity, col_cavity * 0.85, col_cavity * 0.85, Vector2(0.5, 0.5), Vector2(0.3, 0.3), Vector2(0.7, 0.3), front)


static func _emit_wall_cocoon(
	st: SurfaceTool, base: Vector3, right: Vector3, up: Vector3, front: Vector3,
	r: float, length: float, col: Color
) -> void:
	var stacks := 4
	var slices := 6
	var rings: Array = []
	for i in range(stacks + 1):
		var v := float(i) / float(stacks)
		var ring_r := sin(v * PI) * r
		var dist := v * length
		var ring: Array[Vector3] = []
		for j in range(slices):
			var a := float(j) * TAU / float(slices)
			ring.append(base + front * dist + (right * cos(a) + up * sin(a)) * ring_r)
		rings.append(ring)

	for i in range(stacks):
		var c0 := col * (0.65 + 0.35 * float(i) / float(stacks))
		var c1 := col * (0.65 + 0.35 * float(i + 1) / float(stacks))
		for j in range(slices):
			var nj := (j + 1) % slices
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][nj]
			var c: Vector3 = rings[i + 1][nj]
			var d: Vector3 = rings[i + 1][j]
			var mid := (a + b + c + d) * 0.25
			var out_n := (mid - (base + front * (length * 0.5))).normalized()
			_emit_tri_facing(st, a, b, c, c0, c0, c1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, out_n)
			_emit_tri_facing(st, a, c, d, c0, c1, c1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, out_n)


# ==============================================================================
# 4. RỄ CÂY ĐẠI THỤ RỦ TỪ VÁCH CAO 13.5m+ XUỐNG CHÂN TƯỜNG & ÔM BỆ NGAI ONG CHÚA
# ==============================================================================

static func _build_tall_wall_roots(clay_tex: Texture2D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var curves := [
		# Phòng 1 (bám vách Đông-Bắc & Đông-Nam, chừa thoáng lối ngoặt Tây sang Phòng 2)
		[Vector3(12.2, Y_T3 + 14.0, 46.8), Vector3(11.2, Y_T3 + 7.5, 47.4), Vector3(10.2, Y_T3 - 0.2, 48.0)],
		[Vector3(11.8, Y_T3 + 14.0, 56.4), Vector3(10.8, Y_T3 + 7.5, 55.6), Vector3(9.8, Y_T3 - 0.2, 54.8)],
		# Phòng 2 (Kho Mật Tây)
		[Vector3(-37.8, Y_R2 + 14.2, 24.8), Vector3(-36.4, Y_R2 + 7.2, 23.8), Vector3(-35.4, Y_R2 - 0.2, 22.8)],
		[Vector3(-32.2, Y_R2 + 13.8, 11.2), Vector3(-31.2, Y_R2 + 6.8, 12.2), Vector3(-30.2, Y_R2 - 0.2, 13.4)],
		# Phòng 3 (Phòng Ấu Trùng Đông)
		[Vector3(39.6, Y_R3 + 14.2, 8.2), Vector3(38.2, Y_R3 + 7.2, 7.2), Vector3(37.2, Y_R3 - 0.2, 6.2)],
		[Vector3(34.5, Y_R3 + 13.8, -4.8), Vector3(33.4, Y_R3 + 6.8, -3.6), Vector3(32.4, Y_R3 - 0.2, -2.4)],
		# Phòng 4 (Rễ cổ thụ khổng lồ đổ từ vòm 16m ôm lấy Bệ Ngai Ong Chúa & 2 cánh thềm bậc!)
		[Vector3(-12.5, 16.5, -70.5 + R4_Z_SHIFT), Vector3(-11.5, 9.8, -68.5 + R4_Z_SHIFT), Vector3(-10.8, Y_THRONE - 0.2, -66.5 + R4_Z_SHIFT)],
		[Vector3(12.5, 16.5, -70.5 + R4_Z_SHIFT), Vector3(11.5, 9.8, -68.5 + R4_Z_SHIFT), Vector3(10.8, Y_THRONE - 0.2, -66.5 + R4_Z_SHIFT)],
		[Vector3(-30.5, 16.2, -46.5 + R4_Z_SHIFT), Vector3(-29.2, 8.8, -45.5 + R4_Z_SHIFT), Vector3(-28.4, Y_SIDE - 0.2, -44.2 + R4_Z_SHIFT)],
		[Vector3(30.5, 16.2, -46.5 + R4_Z_SHIFT), Vector3(29.2, 8.8, -45.5 + R4_Z_SHIFT), Vector3(28.4, Y_SIDE - 0.2, -44.2 + R4_Z_SHIFT)],
		[Vector3(-26.0, 16.0, -59.0 + R4_Z_SHIFT), Vector3(-24.8, 8.5, -57.5 + R4_Z_SHIFT), Vector3(-23.8, Y_SIDE - 0.2, -56.0 + R4_Z_SHIFT)],
		[Vector3(26.0, 16.0, -59.0 + R4_Z_SHIFT), Vector3(24.8, 8.5, -57.5 + R4_Z_SHIFT), Vector3(23.8, Y_SIDE - 0.2, -56.0 + R4_Z_SHIFT)],
	]
	for rc in curves:
		_emit_root_tube(st, rc, 0.82, 0.38)

	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _make_see_through_wall_mat(clay_tex, Color(0.46, 0.30, 0.20), 0.94))
	return mesh


static func _emit_root_tube(st: SurfaceTool, pts: Array, r0: float, r1: float) -> void:
	var segs := 8
	var rings: Array = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var up_ref := Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT
		var right := tang.cross(up_ref).normalized()
		var up := right.cross(tang).normalized()
		var t := float(i) / float(max(pts.size() - 1, 1))
		var rad := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for s in range(segs):
			var ang := float(s) * TAU / float(segs)
			ring.append(p + (right * cos(ang) + up * sin(ang)) * rad)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var c0 := Color(0.68, 0.54, 0.42)
		var c1 := Color(0.84, 0.68, 0.54)
		var p_i: Vector3 = pts[i]
		var p_next: Vector3 = pts[i + 1]
		for s in range(segs):
			var ns := (s + 1) % segs
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][ns]
			var c: Vector3 = rings[i + 1][ns]
			var d: Vector3 = rings[i + 1][s]
			var out_n: Vector3 = ((a + b + c + d) * 0.25 - (p_i + p_next) * 0.5).normalized()
			_emit_tri_facing(st, a, b, c, c0, c0, c1, Vector2(float(s) * 0.25, float(i)), Vector2(float(s + 1) * 0.25, float(i)), Vector2(float(s + 1) * 0.25, float(i + 1)), out_n)
			_emit_tri_facing(st, a, c, d, c0, c1, c1, Vector2(float(s) * 0.25, float(i)), Vector2(float(s + 1) * 0.25, float(i + 1)), Vector2(float(s) * 0.25, float(i + 1)), out_n)


# ==============================================================================
# 5. THÁC MẬT & HỒ MẬT VÀNG (BAO GỒM 2 THÁC MẬT ĐỔ TỪ BỆ NGAI +3.6m XUỐNG ĐẤU TRƯỜNG 0.0m!)
# ==============================================================================

static func _build_honey_pools() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Phòng 1
	_emit_puddle(st, Vector3(-4.0, Y_T3 + 0.06, 44.2), 2.5, 1.7, 16)
	_emit_puddle(st, Vector3(4.2, Y_T3 + 0.06, 44.2), 2.3, 1.6, 16)
	# Phòng 2 (Kho Mật Tây)
	_emit_puddle(st, Vector3(-33.0, Y_R2 + 0.06, 21.5), 4.2, 5.2, 18)
	_emit_puddle(st, Vector3(-25.5, Y_R2 + 0.06, 12.0), 3.8, 2.4, 16)
	# Phòng 3 (Phòng Ấu Trùng Đông)
	_emit_puddle(st, Vector3(35.5, Y_R3 + 0.06, 4.5), 2.8, 3.4, 16)
	# Phòng 4: 2 hồ mật hoàng gia ở CHÂN BỆ NGAI ONG CHÚA (y = 0.0m, đón 2 thác mật từ Bệ Ngai +3.6m!)
	_emit_puddle(st, Vector3(-9.5, Y_T1 + 0.06, -53.2 + R4_Z_SHIFT), 4.4, 3.2, 18)
	_emit_puddle(st, Vector3(9.5, Y_T1 + 0.06, -53.2 + R4_Z_SHIFT), 4.4, 3.2, 18)

	st.generate_normals()
	var mesh := st.commit()
	var smat := ShaderMaterial.new()
	smat.shader = load(SHADER_POOL_PATH)
	smat.set_shader_parameter(&"color_core", Color(0.76, 0.36, 0.03))
	smat.set_shader_parameter(&"color_edge", Color(0.96, 0.62, 0.10))
	smat.set_shader_parameter(&"color_bubble", Color(1.00, 0.88, 0.42))
	smat.set_shader_parameter(&"ripple_speed", 0.34)
	smat.set_shader_parameter(&"emission_strength", 0.22)
	smat.set_shader_parameter(&"bubble_density", 0.36)
	mesh.surface_set_material(0, smat)
	return mesh


static func _build_honey_falls() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Phòng 1 tường Bắc
	_emit_waterfall_ribbon(st, Vector3(-4.0, Y_T3 + 5.8, 42.3), Vector3(-4.0, Y_T3 + 0.04, 43.9), 1.5)
	# Phòng 2 (Kho Mật Tây): 3 thác mật chảy từ ô tường cao xuống Hồ Mật
	_emit_waterfall_ribbon(st, Vector3(-37.8, Y_R2 + 6.8, 23.8), Vector3(-35.0, Y_R2 + 0.04, 23.4), 2.1)
	_emit_waterfall_ribbon(st, Vector3(-37.6, Y_R2 + 6.2, 17.8), Vector3(-34.8, Y_R2 + 0.04, 18.2), 1.8)
	_emit_waterfall_ribbon(st, Vector3(-26.2, Y_R2 + 6.4, 9.2), Vector3(-25.6, Y_R2 + 0.04, 11.4), 1.7)
	# Phòng 3
	_emit_waterfall_ribbon(st, Vector3(39.8, Y_R3 + 5.8, 4.5), Vector3(37.2, Y_R3 + 0.04, 4.5), 1.5)
	# Phòng 4: 2 Thác mật hoàng gia chảy từ tường sau xuống Bệ Ngai (+3.6m) rồi đổ tiếp xuống Hồ Mật Đấu Trường (0.0m)!
	_emit_waterfall_ribbon(st, Vector3(-9.5, Y_THRONE + 0.06, -56.4 + R4_Z_SHIFT), Vector3(-9.5, Y_T1 + 0.04, -53.6 + R4_Z_SHIFT), 2.4)
	_emit_waterfall_ribbon(st, Vector3(9.5, Y_THRONE + 0.06, -56.4 + R4_Z_SHIFT), Vector3(9.5, Y_T1 + 0.04, -53.6 + R4_Z_SHIFT), 2.4)
	_emit_waterfall_ribbon(st, Vector3(-11.2, Y_THRONE + 7.2, -71.0 + R4_Z_SHIFT), Vector3(-10.5, Y_THRONE + 0.04, -68.2 + R4_Z_SHIFT), 2.0)
	_emit_waterfall_ribbon(st, Vector3(11.2, Y_THRONE + 7.2, -71.0 + R4_Z_SHIFT), Vector3(10.5, Y_THRONE + 0.04, -68.2 + R4_Z_SHIFT), 2.0)

	st.generate_normals()
	var mesh := st.commit()
	var smat := ShaderMaterial.new()
	smat.shader = load(SHADER_FLOW_PATH)
	smat.set_shader_parameter(&"color_top", Color(0.96, 0.68, 0.16))
	smat.set_shader_parameter(&"color_mid", Color(0.84, 0.42, 0.04))
	smat.set_shader_parameter(&"color_deep", Color(0.48, 0.20, 0.02))
	smat.set_shader_parameter(&"color_foam", Color(1.00, 0.88, 0.46))
	smat.set_shader_parameter(&"flow_speed", 0.36)
	smat.set_shader_parameter(&"emission_strength", 0.24)
	mesh.surface_set_material(0, smat)
	return mesh


static func _emit_puddle(st: SurfaceTool, center: Vector3, rx: float, rz: float, segs: int) -> void:
	var c_uv := Vector2(0.5, 0.5)
	for i in range(segs):
		var a0 := float(i) * TAU / float(segs)
		var a1 := float(i + 1) * TAU / float(segs)
		var r0 := 0.84 + 0.24 * _hash2(cos(a0) * 3.1 + center.x, sin(a0) * 3.1 + center.z)
		var r1 := 0.84 + 0.24 * _hash2(cos(a1) * 3.1 + center.x, sin(a1) * 3.1 + center.z)
		var p0 := Vector3(center.x + cos(a0) * rx * r0, center.y, center.z + sin(a0) * rz * r0)
		var p1 := Vector3(center.x + cos(a1) * rx * r1, center.y, center.z + sin(a1) * rz * r1)
		var uv0 := Vector2(0.5 + cos(a0) * 0.48, 0.5 + sin(a0) * 0.48)
		var uv1 := Vector2(0.5 + cos(a1) * 0.48, 0.5 + sin(a1) * 0.48)
		_emit_tri_facing(st, center, p0, p1, Color.WHITE, Color.WHITE, Color.WHITE, c_uv, uv0, uv1, Vector3.UP)


static func _emit_waterfall_ribbon(st: SurfaceTool, top_p: Vector3, bot_p: Vector3, width: float) -> void:
	var horiz := Vector3(bot_p.x - top_p.x, 0.0, bot_p.z - top_p.z)
	if horiz.length_squared() < 0.001:
		horiz = Vector3(0.0, 0.0, 1.0)
	var fwd := horiz.normalized()
	var side := Vector3.UP.cross(fwd).normalized()

	var rows := 8
	var cols := 4
	var grid: Array = []
	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var curve_h := 1.0 - (1.0 - v) * (1.0 - v)
		var curve_y := v * v
		var cx := lerpf(top_p.x, bot_p.x, curve_h)
		var cz := lerpf(top_p.z, bot_p.z, curve_h)
		var cy := lerpf(top_p.y, bot_p.y, curve_y)
		var row_w := width * (0.82 + 0.30 * v)
		var row_pts: Array[Vector3] = []
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var off := (u - 0.5) * row_w
			var bulge := sin(u * PI) * 0.22
			row_pts.append(Vector3(cx, cy, cz) + side * off + fwd * bulge)
		grid.append(row_pts)

	for r in range(rows):
		var v0 := float(r) / float(rows)
		var v1 := float(r + 1) / float(rows)
		for c in range(cols):
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var p00: Vector3 = grid[r][c]
			var p10: Vector3 = grid[r][c + 1]
			var p01: Vector3 = grid[r + 1][c]
			var p11: Vector3 = grid[r + 1][c + 1]
			_emit_tri_facing(st, p00, p10, p11, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), fwd)
			_emit_tri_facing(st, p00, p11, p01, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), fwd)


# ==============================================================================
# 6. MARCHING SQUARES & SMOOTH WALL COLLIDER (ZERO WALL-STICKING!)
# ==============================================================================

static func _extract_smooth_wall_loops(nx: int, nz: int, walk_sdf: Array[float], iso: float) -> Array:
	var segs: Array = []
	for iz in range(nz):
		var z0 := GRID_Z_MIN + float(iz) * STEP
		var z1 := z0 + STEP
		for ix in range(nx):
			var x0 := GRID_X_MIN + float(ix) * STEP
			var x1 := x0 + STEP
			var i00 := iz * (nx + 1) + ix
			var v00 := walk_sdf[i00] - iso
			var v10 := walk_sdf[i00 + 1] - iso
			var v11 := walk_sdf[i00 + (nx + 1) + 1] - iso
			var v01 := walk_sdf[i00 + (nx + 1)] - iso

			var mask := 0
			if v00 < 0.0: mask |= 1
			if v10 < 0.0: mask |= 2
			if v11 < 0.0: mask |= 4
			if v01 < 0.0: mask |= 8
			if mask == 0 or mask == 15:
				continue

			var p_top := Vector2(lerpf(x0, x1, _iso_t(v00, v10)), z0)
			var p_right := Vector2(x1, lerpf(z0, z1, _iso_t(v10, v11)))
			var p_bot := Vector2(lerpf(x0, x1, _iso_t(v01, v11)), z1)
			var p_left := Vector2(x0, lerpf(z0, z1, _iso_t(v00, v01)))

			match mask:
				1, 14: segs.append([p_left, p_top])
				2, 13: segs.append([p_top, p_right])
				3, 12: segs.append([p_left, p_right])
				4, 11: segs.append([p_right, p_bot])
				5:
					segs.append([p_left, p_top])
					segs.append([p_right, p_bot])
				6, 9: segs.append([p_top, p_bot])
				7, 8: segs.append([p_left, p_bot])
				10:
					segs.append([p_top, p_right])
					segs.append([p_left, p_bot])

	var raw_loops := _stitch_segments_to_polylines(segs)
	var smoothed_loops: Array = []
	for loop in raw_loops:
		var pts: Array[Vector2] = loop["points"]
		var closed: bool = loop["closed"]
		if pts.size() < 2:
			continue
		for _iter in range(3):
			var nxt: Array[Vector2] = []
			nxt.resize(pts.size())
			for i in range(pts.size()):
				if not closed and (i == 0 or i == pts.size() - 1):
					nxt[i] = pts[i]
				else:
					var prev_p := pts[(i - 1 + pts.size()) % pts.size()]
					var next_p := pts[(i + 1) % pts.size()]
					nxt[i] = pts[i] * 0.50 + (prev_p + next_p) * 0.25
			pts = nxt

		var clean: Array[Vector2] = [pts[0]]
		for i in range(1, pts.size()):
			if pts[i].distance_to(clean[clean.size() - 1]) >= 0.60:
				clean.append(pts[i])
		if closed and clean.size() > 2 and clean[0].distance_to(clean[clean.size() - 1]) < 0.50:
			clean.pop_back()
		smoothed_loops.append({"points": clean, "closed": closed})
	return smoothed_loops


static func _build_wall_collider_from_loops(loops: Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for loop in loops:
		var clean: Array[Vector2] = loop["points"]
		var closed: bool = loop["closed"]
		var seg_count := clean.size() if closed else (clean.size() - 1)
		for i in range(seg_count):
			var a2 := clean[i]
			var b2 := clean[(i + 1) % clean.size()]
			var edge := b2 - a2
			if edge.length_squared() < 0.04:
				continue
			var mid := (a2 + b2) * 0.5
			var n2 := Vector2(-edge.y, edge.x).normalized()
			if _eval_walk_sdf(mid.x - n2.x * 0.35, mid.y - n2.y * 0.35) < _eval_walk_sdf(mid.x + n2.x * 0.35, mid.y + n2.y * 0.35):
				n2 = -n2
			var desired_n := Vector3(n2.x, 0.0, n2.y)

			var ha := _eval_walk_height(a2.x, a2.y)
			var hb := _eval_walk_height(b2.x, b2.y)
			var a_bot := Vector3(a2.x, ha - 2.0, a2.y)
			var b_bot := Vector3(b2.x, hb - 2.0, b2.y)
			var a_top := Vector3(a2.x, ha + 14.0, a2.y)
			var b_top := Vector3(b2.x, hb + 14.0, b2.y)

			_append_col_tri_facing(faces, a_bot, b_bot, b_top, desired_n)
			_append_col_tri_facing(faces, a_bot, b_top, a_top, desired_n)
	return faces


static func _sample_polyline(pts: Array[Vector2], cum_s: Array[float], closed: bool, s: float) -> Dictionary:
	var seg_cnt := pts.size() if closed else (pts.size() - 1)
	var idx := 0
	var lo := 0
	var hi := seg_cnt - 1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		if cum_s[mid + 1] < s:
			lo = mid + 1
		else:
			idx = mid
			hi = mid - 1
	var a := pts[idx]
	var b := pts[(idx + 1) % pts.size()]
	var seg_len := maxf(cum_s[idx + 1] - cum_s[idx], 0.0001)
	var t := clampf((s - cum_s[idx]) / seg_len, 0.0, 1.0)
	return {"pos": a.lerp(b, t), "tan": (b - a).normalized()}


static func _stitch_segments_to_polylines(segs: Array) -> Array:
	var adj: Dictionary = {}
	var key_to_pt: Dictionary = {}
	var used: Array[bool] = []
	used.resize(segs.size())
	used.fill(false)

	for i in range(segs.size()):
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		var ka := _pt_key(a)
		var kb := _pt_key(b)
		if ka == kb:
			used[i] = true
			continue
		key_to_pt[ka] = a
		key_to_pt[kb] = b
		if not adj.has(ka): adj[ka] = []
		if not adj.has(kb): adj[kb] = []
		adj[ka].append([i, kb])
		adj[kb].append([i, ka])

	var polylines: Array = []
	for i in range(segs.size()):
		if used[i]:
			continue
		used[i] = true
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		var ka := _pt_key(a)
		var kb := _pt_key(b)
		var chain: Array[Vector2] = [a, b]
		var cur_k := kb
		var start_k := ka
		var is_closed := false

		while true:
			var found := false
			if adj.has(cur_k):
				for entry in adj[cur_k]:
					var ei: int = entry[0]
					var nk: String = entry[1]
					if not used[ei]:
						used[ei] = true
						if nk == start_k:
							is_closed = true
							found = false
							break
						chain.append(key_to_pt[nk])
						cur_k = nk
						found = true
						break
			if not found:
				break

		if not is_closed:
			var head_k := start_k
			while true:
				var found_h := false
				if adj.has(head_k):
					for entry in adj[head_k]:
						var ei: int = entry[0]
						var nk: String = entry[1]
						if not used[ei]:
							used[ei] = true
							if nk == cur_k:
								is_closed = true
								found_h = false
								break
							chain.push_front(key_to_pt[nk])
							head_k = nk
							found_h = true
							break
				if not found_h:
					break

		polylines.append({"points": chain, "closed": is_closed})
	return polylines


static func _pt_key(p: Vector2) -> String:
	return "%d_%d" % [int(round(p.x * 100.0)), int(round(p.y * 100.0))]


static func _iso_t(va: float, vb: float) -> float:
	var denom := vb - va
	if absf(denom) < 0.00001:
		return 0.5
	return clampf(-va / denom, 0.05, 0.95)


# ==============================================================================
# TIỆN ÍCH MATERIAL, TEXTURE & TOÁN HỌC
# ==============================================================================

static func _make_see_through_wall_mat(tex: Texture2D, tint: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER_WALL_ST_PATH)
	m.set_shader_parameter(&"albedo_texture", tex)
	m.set_shader_parameter(&"albedo_color", tint)
	m.set_shader_parameter(&"use_vertex_color", true)
	m.set_shader_parameter(&"roughness_val", rough)
	m.set_shader_parameter(&"enable_see_through", true)
	m.set_shader_parameter(&"fade_opacity", 0.08)
	m.set_shader_parameter(&"cutout_radius", 9.5)
	m.set_shader_parameter(&"view_slope", 1.732)
	return m


static func _make_pixel_std_mat(tex: Texture2D, tint: Color, rough: float, use_vcol: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.vertex_color_use_as_albedo = use_vcol
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _load_or_generate_floor_texture(save_path: String) -> Texture2D:
	if ResourceLoader.exists(save_path):
		var existing := load(save_path) as Texture2D
		if existing != null:
			return existing
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var palette := [
		Color(0.24, 0.18, 0.14),
		Color(0.32, 0.24, 0.18),
		Color(0.41, 0.31, 0.23),
		Color(0.50, 0.38, 0.28),
		Color(0.58, 0.43, 0.24),
	]
	for y in sz:
		for x in sz:
			var fx := float(x) / float(sz)
			var fy := float(y) / float(sz)
			var v := _tile_fbm(fx * 6.0, fy * 6.0, 6.0) * 0.65 + _tile_fbm(fx * 16.0, fy * 16.0, 16.0) * 0.35
			img.set_pixel(x, y, palette[clampi(int(v * 5.0), 0, 4)])
	img.save_png(ProjectSettings.globalize_path(save_path))
	return ImageTexture.create_from_image(img)


static func _region_weight(d: float) -> float:
	return exp(-maxf(d, -1.5) * 0.95)


static func _polyline_ramp_eval(x: float, z: float, a: Vector2, b: Vector2, c: Vector2, rad: float, h0: float, h1: float) -> Vector2:
	var p := Vector2(x, z)
	var ab := b - a; var bc := c - b
	var len_ab := ab.length(); var len_bc := bc.length()
	var total := len_ab + len_bc
	var t1 := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var dist1 := (p - (a + ab * t1)).length()
	var t2 := clampf((p - b).dot(bc) / maxf(bc.length_squared(), 0.0001), 0.0, 1.0)
	var dist2 := (p - (b + bc * t2)).length()
	var sd := minf(dist1, dist2) - rad
	var s_along := (t1 * len_ab) if dist1 <= dist2 else (len_ab + t2 * len_bc)
	var u := clampf(s_along / maxf(total, 0.0001), 0.0, 1.0)
	return Vector2(sd, lerpf(h0, h1, _smoothstep_val(u)))


static func _smoothstep_val(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


static func _sd_ellipse(x: float, z: float, cx: float, cz: float, rx: float, rz: float) -> float:
	var dx := (x - cx) / rx
	var dz := (z - cz) / rz
	return (sqrt(dx * dx + dz * dz) - 1.0) * minf(rx, rz)


static func _sd_capsule(x: float, z: float, ax: float, az: float, bx: float, bz: float, r: float) -> float:
	var pax := x - ax; var paz := z - az
	var bax := bx - ax; var baz := bz - az
	var h := clampf((pax * bax + paz * baz) / maxf(bax * bax + baz * baz, 0.0001), 0.0, 1.0)
	var dx := pax - bax * h
	var dz := paz - baz * h
	return sqrt(dx * dx + dz * dz) - r


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


static func _hash2(x: float, y: float) -> float:
	var s := sin(x * 127.1 + y * 311.7) * 43758.5453
	return s - floorf(s)


static func _vnoise2(x: float, y: float) -> float:
	var ix := floorf(x); var iy := floorf(y)
	var fx := x - ix; var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := _hash2(ix, iy); var b := _hash2(ix + 1.0, iy)
	var c := _hash2(ix, iy + 1.0); var d := _hash2(ix + 1.0, iy + 1.0)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func _fbm2(x: float, y: float) -> float:
	return _vnoise2(x, y) * 0.65 + _vnoise2(x * 2.07 + 13.1, y * 2.07 - 7.3) * 0.35


static func _tile_fbm(x: float, y: float, period: float) -> float:
	var v := 0.0; var amp := 0.6; var p := period; var fx := x; var fy := y
	for _i in range(3):
		var ix0 := int(floorf(fx)) % int(p)
		var iy0 := int(floorf(fy)) % int(p)
		if ix0 < 0: ix0 += int(p)
		if iy0 < 0: iy0 += int(p)
		var ix1 := (ix0 + 1) % int(p)
		var iy1 := (iy0 + 1) % int(p)
		var tx := fx - floorf(fx); var ty := fy - floorf(fy)
		var ux := tx * tx * (3.0 - 2.0 * tx); var uy := ty * ty * (3.0 - 2.0 * ty)
		v += lerpf(lerpf(_hash2(float(ix0), float(iy0)), _hash2(float(ix1), float(iy0)), ux),
			lerpf(_hash2(float(ix0), float(iy1)), _hash2(float(ix1), float(iy1)), ux), uy) * amp
		fx *= 2.0; fy *= 2.0; p *= 2.0; amp *= 0.5
	return clampf(v, 0.0, 1.0)


static func _emit_tri_facing(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
	ca: Color, cb: Color, cc: Color,
	uva: Vector2, uvb: Vector2, uvc: Vector2, desired_dir: Vector3
) -> void:
	var n := (c - a).cross(b - a)
	if n.dot(desired_dir) < 0.0:
		var tb := b; b = c; c = tb
		var tcb := cb; cb = cc; cc = tcb
		var tuvb := uvb; uvb = uvc; uvc = tuvb
	st.set_color(ca); st.set_uv(uva); st.add_vertex(a)
	st.set_color(cb); st.set_uv(uvb); st.add_vertex(b)
	st.set_color(cc); st.set_uv(uvc); st.add_vertex(c)


static func _append_col_tri_up(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (c - a).cross(b - a).y >= 0.0:
		faces.append(a); faces.append(b); faces.append(c)
	else:
		faces.append(a); faces.append(c); faces.append(b)


static func _append_col_tri_facing(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, desired_n: Vector3) -> void:
	if (c - a).cross(b - a).dot(desired_n) >= 0.0:
		faces.append(a); faces.append(b); faces.append(c)
	else:
		faces.append(a); faces.append(c); faces.append(b)


static func _strip_noise_emitter_override(scene_path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(scene_path)
	var txt := FileAccess.get_file_as_string(abs_path)
	var lines := txt.split("\n")
	var out: PackedStringArray = []
	var skip_block := false
	for line in lines:
		if line.begins_with("[node ") or line.begins_with("[editable ") or line.begins_with("[connection "):
			skip_block = line.begins_with("[node name=\"NoiseEmitter\"") or line.begins_with("[node name=\"PhantomCameraHost\"")
		if not skip_block:
			out.append(line)
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	assert(f != null, "Không ghi lại được %s" % scene_path)
	f.store_string("\n".join(out))
	f.close()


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


static func _add_omni(parent: Node3D, owner_root: Node, node_name: String, pos: Vector3, col: Color, energy: float, rng: float, atten: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = atten
	l.shadow_enabled = false
	_add(parent, l, owner_root)
	return l


static func _add_marker(parent: Node3D, owner_root: Node, node_name: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = node_name
	m.position = pos
	_add(parent, m, owner_root)
	return m


static func _add_enemy_group(parent: Node3D, owner_root: Node, script_res: Resource, group_name: String, pos: Vector3, flag: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	g.position = pos
	g.set_script(script_res)
	g.set(&"cleared_flag", flag)
	g.set(&"shared_aggro", true)
	g.set(&"shared_home", true)
	_add(parent, g, owner_root)
	return g


static func _add_bee(parent: Node3D, owner_root: Node, bee_packed: PackedScene, node_name: String, pos: Vector3) -> Node3D:
	var b := bee_packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	b.name = node_name
	b.position = pos
	_add(parent, b, owner_root)
	return b
