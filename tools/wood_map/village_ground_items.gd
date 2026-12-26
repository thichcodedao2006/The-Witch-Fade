extends SceneTree
# Chạy: godot --headless --path . -s res://tools/wood_map/village_ground_items.gd
# Tạo hai vật liệu nền làng và ba tile trong village_floor_library: 11 nền đá phiến, 12 đường nối hai làng, 13 lối đi Mộc Thành.
# Mã 0–10 giữ nguyên. Chạy lại được nhiều lần; chạy lại sau khi dựng lại thư viện bằng tools/build_village_floors.gd.
# Ảnh do tools/wood_map/village_ground.py tạo. Va chạm chép từ tile cũ ở đúng chỗ đó nên mặt đất cao như trước.
const DIR := "res://assets/meshes/village_ground/"
const LIB := "res://assets/meshes/village_floor_library.meshlib"
const LIB_UID := "uid://7k15rlvgmuvx"
const SHADER := "res://assets/shaders/world/village_ground.gdshader"
const TERRAIN := "res://assets/meshes/HeMoc_DiaHinh_v2/"
const SAND := TERRAIN + "Textures/Nen_SaMac/Cat_01.png"
const GRASS := TERRAIN + "Textures/ChuyenTiep_CoToi_Co/CoToiCo_O.png"
## Tên theo tiền tố trong scripts/audio/footstep_surface.gd: floor_tile_ = nền cứng, drought_floor_ = đất.
const FLOOR := 11
const ROAD := 12
const CASTLE := 13


func _init() -> void:
	var sand := _material("village_ground_sand.tres", SAND)
	var grass := _material("village_ground_grass.tres", GRASS)
	var lib: MeshLibrary = load(LIB)
	var drought: MeshLibrary = load("res://assets/meshes/drought_world_v2.meshlib")
	var terrain: MeshLibrary = load(TERRAIN + "HeMoc_DiaHinh_v2.meshlib")
	_item(lib, FLOOR, "floor_tile_flagstone", _slab(0.05, -0.1, true, sand), lib, lib.find_item_by_name("floor_tile_small"), 0.0)
	_item(lib, ROAD, "drought_floor_village_road", _slab(0.0, 0.0, false, sand), drought, drought.find_item_by_name("drought_floor_path_brown"), -1.0)
	_item(lib, CASTLE, "floor_tile_flagstone_castle", _slab(0.0, 0.0, true, grass), terrain, terrain.find_item_by_name("San_CoGach_O"), -1.0)
	var err := ResourceSaver.save(lib, LIB, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.set_uid(LIB, ResourceUID.text_to_id(LIB_UID))      # lưu bằng script làm mất mã mà wood.tscn dùng
	print("RESULT ", "đã lưu" if err == OK else "LỖI %d" % err, " ", lib.get_item_list())
	quit(err)


func _material(file: String, around: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	for t: String in ["stone_color", "stone_data", "pebble_color", "pebble_id", "route_map", "cell_map"]:
		m.set_shader_parameter(t, load(DIR + t + ".png"))
	m.set_shader_parameter("around", load(around))
	ResourceSaver.save(m, DIR + file)
	# Chạy headless không đọc được giá trị mặc định của shader nên ghi ra "= null": bỏ các dòng đó để dùng mặc định.
	var lines := Array(FileAccess.get_file_as_string(DIR + file).split("\n")).filter(func(l: String) -> bool: return not l.ends_with(" = null"))
	var f := FileAccess.open(DIR + file, FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	return ResourceLoader.load(DIR + file, "", ResourceLoader.CACHE_MODE_REPLACE)


## Tấm 2 × 2 m, mặt trên ở top. Có bottom thấp hơn thì thêm bốn mặt bên để mép không hở; mặt bên cũng hướng pháp tuyến lên
## cho sáng bằng mặt trên. UV2.x báo cho shader biết đây là ô lát đá.
func _slab(top: float, bottom: float, paved: bool, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var ring := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var quads := [ring.map(func(c: Vector2) -> Vector3: return Vector3(c.x, top, c.y))]
	if bottom < top:
		for i in 4:
			var a: Vector2 = ring[i]
			var b: Vector2 = ring[(i + 1) % 4]
			quads.append([Vector3(b.x, top, b.y), Vector3(a.x, top, a.y), Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y)])
	for q: Array in quads:
		for i: int in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = q[i]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.5 + Vector2(0.5, 0.5))
			st.set_uv2(Vector2(1.0 if paved else 0.0, 0.0))
			st.add_vertex(v)
	st.index()
	return st.commit()


func _item(lib: MeshLibrary, id: int, title: String, mesh: ArrayMesh, from: MeshLibrary, from_id: int, lift: float) -> void:
	if not id in lib.get_item_list():
		lib.create_item(id)
	mesh.resource_name = title
	lib.set_item_name(id, title)
	lib.set_item_mesh(id, mesh)
	lib.set_item_mesh_cast_shadow(id, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	var shapes := from.get_item_shapes(from_id).duplicate()
	for i in range(0, shapes.size(), 2):
		shapes[i] = (shapes[i] as Shape3D).duplicate()
		shapes[i + 1] = (shapes[i + 1] as Transform3D).translated(Vector3.UP * lift)
	lib.set_item_shapes(id, shapes)
