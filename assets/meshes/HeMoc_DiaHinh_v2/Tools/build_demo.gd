extends SceneTree
## Bản đồ mẫu v3: làng cỏ (trái) + sa mạc (phải)
const B := "res://assets/meshes/HeMoc_DiaHinh_v2/"
var lib: MeshLibrary
var gm: GridMap
func put(x: int, y: int, z: int, n: String) -> void:
	var i := lib.find_item_by_name(n)
	if i < 0: push_error("thiếu khối " + n)
	gm.set_cell_item(Vector3i(x, y, z), i)
func near(c: Vector2i, s: Dictionary) -> bool:
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if s.has(c + Vector2i(dx, dz)): return true
	return false

func _init() -> void:
	lib = load(B + "HeMoc_DiaHinh_v2.meshlib")
	var root3 := Node3D.new(); root3.name = "Demo_DiaHinh"
	gm = GridMap.new(); gm.name = "GridMap"; gm.mesh_library = lib; gm.cell_size = Vector3(2, 2, 2); root3.add_child(gm)
	var W := 28; var H := 15; var DES := 15   # cột x >= DES là sa mạc
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	# ---------- vùng làng ----------
	var dark := {}      # mảng cỏ tối (dưới tán cây)
	for c in [Vector2i(1, 9), Vector2i(2, 9), Vector2i(1, 10), Vector2i(2, 10), Vector2i(3, 10), Vector2i(1, 11), Vector2i(2, 11), Vector2i(3, 11), Vector2i(2, 12),
			Vector2i(11, 10), Vector2i(12, 10), Vector2i(11, 11), Vector2i(12, 11), Vector2i(13, 11), Vector2i(12, 12)]: dark[c] = true
	var path := {}; var cob := {}; var farm := {}; var brick := {}
	for z in range(8, 15): brick[Vector2i(6, z)] = true; brick[Vector2i(7, z)] = true   # đường chính lát gạch
	for x in range(8, 15): path[Vector2i(x, 8)] = true; path[Vector2i(x, 9)] = true   # lối cát dẫn sang sa mạc
	for x in range(5, 10):
		for z in range(5, 8): cob[Vector2i(x, z)] = true
	cob.erase(Vector2i(5, 5)); cob.erase(Vector2i(9, 5))
	for x in range(1, 4):
		for z in range(4, 7): farm[Vector2i(x, z)] = true
	# ---------- vùng sa mạc ----------
	var oasis := {}
	for c in [Vector2i(21, 9), Vector2i(22, 9), Vector2i(20, 10), Vector2i(21, 10), Vector2i(22, 10), Vector2i(23, 10), Vector2i(21, 11), Vector2i(22, 11), Vector2i(22, 12)]: oasis[c] = true
	var crack := {}
	for x in range(16, 19):
		for z in range(11, 14): crack[Vector2i(x, z)] = true
	# nền
	var light_near_dark := []; var light_other := []
	for x in W:
		for z in H:
			var c := Vector2i(x, z)
			if x < DES:
				if dark.has(c): put(x, 0, z, "San_Co_05_ToiHoa" if rng.randf() < 0.2 else "San_Co_04_Toi")
				elif farm.has(c): put(x, 0, z, "San_Dat_03_LuongCay")
				elif path.has(c) or cob.has(c) or brick.has(c): pass
				else:
					var r := rng.randf()
					put(x, 0, z, "San_Co_02_Hoa" if r < 0.15 else ("San_Co_03_CoBaLa" if r < 0.28 else "San_Co_01"))
					if near(c, dark): light_near_dark.append(c)
					else: light_other.append(c)
			else:
				if oasis.has(c): put(x, 0, z, "San_Co_05_ToiHoa" if rng.randf() < 0.3 else "San_Co_04_Toi")
				elif crack.has(c): put(x, 0, z, "San_Cat_04_NutKho")
				else:
					var r := rng.randf()
					var dune := x >= 19 and z >= 11
					put(x, 0, z, "San_Cat_02_GonSong" if dune else ("San_Cat_03_SoiDa" if r < 0.1 else "San_Cat_01"))
	# chuyển tiếp: cỏ tối ↔ cỏ, lối cát, đá cuội, ruộng giữ nguyên
	var all_light := light_near_dark + light_other
	var non_grass := path.keys() + cob.keys() + farm.keys() + brick.keys()
	var desert_cells := []
	for x in range(DES, W):
		for z in H: desert_cells.append(Vector2i(x, z))
	HemocAutotile.paint_path(gm, light_near_dark, "CoToiCo", 0, light_other + non_grass + desert_cells)
	HemocAutotile.paint_path(gm, path.keys(), "CoDat", 0, cob.keys() + farm.keys() + desert_cells + brick.keys())
	HemocAutotile.paint_path(gm, brick.keys(), "CoGach", 0, cob.keys() + path.keys() + farm.keys())
	HemocAutotile.paint_path(gm, cob.keys(), "CoDa", 0, path.keys() + farm.keys() + brick.keys())
	# mép cỏ → sa mạc: ô cát sát cỏ dùng bộ cỏ–đất (lối đất là cát)
	var desert := []
	for x in range(DES, W):
		for z in H:
			if not oasis.has(Vector2i(x, z)): desert.append(Vector2i(x, z))
	var edge_sand := []
	for c in desert:
		if c.x <= DES + 0: edge_sand.append(c)
	var desert_and_path := desert + path.keys()
	HemocAutotile.paint_path(gm, edge_sand, "CoDat", 0, desert_and_path)
	# ốc đảo: ô cát quanh mảng cỏ tối
	var sand_near_oasis := []
	for c in desert:
		if near(c, oasis) and c.x > DES: sand_near_oasis.append(c)
	HemocAutotile.paint_path(gm, sand_near_oasis, "CoToiCat", 0, desert)
	# đồi cỏ (làng) và đồi đá cát (sa mạc), góc bo tròn
	var hill := []
	for x in range(0, 5):
		for z in range(0, 3): hill.append(Vector2i(x, z))
	for z in range(3, 5): hill.append(Vector2i(0, z)); hill.append(Vector2i(1, z))
	HemocAutotile.paint_hill(gm, hill, 1)
	var mesa := []
	for x in range(19, 27):
		for z in range(1, 5): mesa.append(Vector2i(x, z))
	for z in range(5, 8): mesa.append(Vector2i(25, z)); mesa.append(Vector2i(26, z))
	HemocAutotile.paint_hill(gm, mesa, 1, "Cat", "San_Cat_01")
	# ánh sáng dịu + camera 2.5D
	var sun := DirectionalLight3D.new(); sun.name = "Sun"; sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_energy = 0.34; sun.light_color = Color(1.0, 0.93, 0.8); sun.shadow_enabled = true; root3.add_child(sun)
	var env := WorldEnvironment.new(); env.name = "Env"; var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#2E301A")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.92, 0.86, 0.76); e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e; root3.add_child(env)
	var cam := Camera3D.new(); cam.name = "Camera2_5D"; cam.fov = 38; root3.add_child(cam)
	cam.position = Vector3(28, 40, 50); cam.rotation_degrees = Vector3(-52, 0, 0); cam.current = true
	for n in root3.get_children(): n.owner = root3
	var ps := PackedScene.new(); ps.pack(root3)
	print("demo ", ResourceSaver.save(ps, B + "Demo_DiaHinh.tscn"))
	quit()
