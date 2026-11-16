@tool
extends EditorScript

## Tự động import Cây và Đá (CÓ collision) từ assets/nature_pack vào object_library.
## Đồng thời có thể tạo foliage_library cho Cỏ, Hoa, Nấm, Sỏi (KHÔNG collision).
## Vật có collision (đủ cao để che nhân vật) được thay vật liệu bằng shader khoét lỗ
## (see_through_env), giữ nguyên màu / texture / màu đỉnh của vật liệu gốc.
##
## CÁCH CHẠY:
## 1. Mở file này trong Godot Script Editor.
## 2. Nhấn menu File | Run (hoặc phím tắt Ctrl + Shift + X).
## 3. Xem kết quả in ra ở panel Output phía dưới.

const SOURCE_DIR := "res://assets/nature_pack"

# Đầu ra cho vật thể CÓ collision (Cây, Đá) -> Dùng cho GridMap "Objects"
const OBJECT_SCENE_OUTPUT := "res://assets/meshes/object_library.tscn"
const OBJECT_MESHLIB_OUTPUT := "res://assets/meshes/object_library.meshlib"

# Đầu ra cho vật thể KHÔNG collision (Cỏ, Hoa, Nấm, Sỏi) -> Dùng cho GridMap "Foliage/Decors"
const BUILD_FOLIAGE := false
const FOLIAGE_SCENE_OUTPUT := "res://assets/meshes/foliage_library.tscn"
const FOLIAGE_MESHLIB_OUTPUT := "res://assets/meshes/foliage_library.meshlib"

# Shader khoét lỗ cho vật cản. Tắt để dùng vật liệu gốc (so sánh, gỡ lỗi).
const USE_SEE_THROUGH := true
const SEE_THROUGH_SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"

# Khoảng cách xếp hàng trong scene để dễ quan sát trực quan
const SHELF_SPACING := 4.0
const SHELF_COLUMNS := 6

# Scale dành cho các khối núi đá tạo từ Rock_Medium
const MOUNTAIN_SCALE := 5.0
const MOUNTAIN_LARGE_SCALE := 10.0

## Vật liệu gốc -> ShaderMaterial khoét lỗ (dùng lại cho các mesh có chung vật liệu).
static var _see_through_cache: Dictionary = {}
static var _see_through_shader: Shader


func _run() -> void:
	run_build()


static func run_build() -> void:
	print("=== BẮT ĐẦU IMPORT NATURE PACK ===")
	_see_through_cache.clear()
	if USE_SEE_THROUGH:
		_see_through_shader = load(SEE_THROUGH_SHADER_PATH)
		if _see_through_shader == null:
			push_warning("Không tìm thấy shader %s, dùng vật liệu gốc" % SEE_THROUGH_SHADER_PATH)

	var dir := DirAccess.open(SOURCE_DIR)
	if dir == null:
		push_error("Không thể mở thư mục: %s" % SOURCE_DIR)
		return

	var files := dir.get_files()
	files.sort()

	var object_files: Array[String] = []
	var foliage_files: Array[String] = []

	for file: String in files:
		if not file.ends_with(".gltf"):
			continue
		var item_name := file.get_basename()
		if _is_collision_object(item_name):
			object_files.append(file)
		else:
			foliage_files.append(file)

	# 1. Dựng Object Library (Cây & Đá có Collision, có shader khoét lỗ)
	_build_library("ObjectLibrary", object_files, OBJECT_SCENE_OUTPUT, OBJECT_MESHLIB_OUTPUT, true)

	# 2. Dựng Foliage Library (Cỏ, Hoa, Nấm, Sỏi KHÔNG Collision, vật liệu gốc)
	if BUILD_FOLIAGE:
		_build_library("FoliageLibrary", foliage_files, FOLIAGE_SCENE_OUTPUT, FOLIAGE_MESHLIB_OUTPUT, false)

	# Làm mới dock FileSystem trong Godot Editor
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()

	print("=== HOÀN TẤT IMPORT NATURE PACK ===")


## Phân loại: Các vật thể cản đường (Cây, Đá lớn) cần có collision
static func _is_collision_object(item_name: String) -> bool:
	for prefix in ["CommonTree_", "DeadTree_", "Pine_", "TwistedTree_", "Rock_Medium_"]:
		if item_name.begins_with(prefix):
			return true
	return false


## Xây dựng Scene (.tscn) và xuất trực tiếp ra MeshLibrary (.meshlib)
static func _build_library(root_name: String, file_list: Array[String], scene_path: String,
		meshlib_path: String, with_collision: bool) -> void:
	print("\n--- Đang xử lý %s (%d files) ---" % [root_name, file_list.size()])
	var root := Node3D.new()
	root.name = root_name

	var mesh_lib := MeshLibrary.new()
	var index := 0

	# Giữ lại item "Tree" có sẵn từ trước nếu có trong object_library
	if root_name == "ObjectLibrary" and ResourceLoader.exists("res://assets/models/map/tree.tres"):
		var old_tree_mesh: Mesh = load("res://assets/models/map/tree.tres")
		if old_tree_mesh:
			_add_item_to_library(root, mesh_lib, "Tree", old_tree_mesh, index, true)
			index += 1

	for file in file_list:
		var item_name := file.get_basename()
		var mesh := _load_mesh(SOURCE_DIR + "/" + file)
		if mesh == null:
			push_warning("%s: Không tìm thấy Mesh" % file)
			continue
		_add_item_to_library(root, mesh_lib, item_name, mesh, index, with_collision)
		index += 1

	# Thêm các khối núi đá (5x và 10x) từ Rock_Medium vào cuối ObjectLibrary
	if root_name == "ObjectLibrary":
		# 1. Núi đá vừa (scale 5x)
		var rocks_5x := [
			{"name": "Rock_Mountain_1", "file": "Rock_Medium_1.gltf"},
			{"name": "Rock_Mountain_2", "file": "Rock_Medium_2.gltf"},
			{"name": "Rock_Mountain_3", "file": "Rock_Medium_3.gltf"}
		]
		for m_info in rocks_5x:
			var base_mesh := _load_mesh(SOURCE_DIR + "/" + m_info["file"])
			if base_mesh:
				var mountain_mesh := _scale_mesh(base_mesh, MOUNTAIN_SCALE)
				_add_item_to_library(root, mesh_lib, m_info["name"], mountain_mesh, index, with_collision)
				index += 1

		# 2. Núi đá lớn (scale 10x)
		var rocks_10x := [
			{"name": "Rock_Mountain_Large_1", "file": "Rock_Medium_1.gltf"},
			{"name": "Rock_Mountain_Large_2", "file": "Rock_Medium_2.gltf"},
			{"name": "Rock_Mountain_Large_3", "file": "Rock_Medium_3.gltf"}
		]
		for m_info in rocks_10x:
			var base_mesh := _load_mesh(SOURCE_DIR + "/" + m_info["file"])
			if base_mesh:
				var mountain_mesh := _scale_mesh(base_mesh, MOUNTAIN_LARGE_SCALE)
				_add_item_to_library(root, mesh_lib, m_info["name"], mountain_mesh, index, with_collision)
				index += 1

	# Lưu file .tscn để xem trực quan và chỉnh sửa thủ công nếu cần
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, scene_path)
	if err != OK:
		push_error("Lưu Scene thất bại: %s (Mã lỗi: %d)" % [scene_path, err])
	else:
		print("Đã lưu Scene: %s" % scene_path)

	# Lưu trực tiếp file .meshlib để GridMap nhận luôn không cần export tay
	var lib_err := ResourceSaver.save(mesh_lib, meshlib_path)
	if lib_err != OK:
		push_error("Lưu MeshLibrary thất bại: %s (Mã lỗi: %d)" % [meshlib_path, lib_err])
	else:
		print("Đã lưu MeshLibrary: %s" % meshlib_path)

	root.free()


static func _add_item_to_library(root: Node3D, mesh_lib: MeshLibrary, item_name: String,
		mesh: Mesh, index: int, with_collision: bool) -> void:
	# 0. Vật cản (có collision): thay vật liệu bằng shader khoét lỗ
	var see_through := with_collision and USE_SEE_THROUGH and _see_through_shader != null
	if see_through:
		mesh = _make_see_through(mesh)

	# 1. Tạo MeshInstance3D trong Scene
	var instance := MeshInstance3D.new()
	instance.name = item_name
	instance.mesh = mesh
	var pos_x := (index % SHELF_COLUMNS) * SHELF_SPACING
	var pos_z := (index / SHELF_COLUMNS) * SHELF_SPACING
	if item_name.begins_with("Rock_Mountain_Large"):
		var m_idx := int(item_name.substr(item_name.length() - 1)) - 1
		pos_x = m_idx * 40.0
		pos_z = 52.0
	elif item_name.begins_with("Rock_Mountain"):
		var m_idx := int(item_name.substr(item_name.length() - 1)) - 1
		pos_x = m_idx * 20.0
		pos_z = 24.0
	instance.position = Vector3(pos_x, 0.0, pos_z)
	root.add_child(instance)
	instance.owner = root

	# 2. Đăng ký vào MeshLibrary
	var item_id := mesh_lib.get_last_unused_item_id()
	mesh_lib.create_item(item_id)
	mesh_lib.set_item_name(item_id, item_name)
	mesh_lib.set_item_mesh(item_id, mesh)

	# 3. Tạo Collision nếu được yêu cầu
	if with_collision:
		var shape_info := _create_shape_for(item_name, mesh)
		var shape: Shape3D = shape_info[0]
		var xform: Transform3D = shape_info[1]
		var shape_desc: String = shape_info[2]

		var body := StaticBody3D.new()
		body.name = "StaticBody3D"
		instance.add_child(body)
		body.owner = root

		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = shape
		col.transform = xform
		body.add_child(col)
		col.owner = root

		# Gán shape vào MeshLibrary để GridMap tự sinh va chạm
		mesh_lib.set_item_shapes(item_id, [shape, xform])
		print("  [+] %-24s -> Collision: %s%s" % [item_name, shape_desc, " | khoét lỗ" if see_through else ""])
	else:
		print("  [-] %-24s -> Không collision (Pass-through)" % item_name)


## Tạo hình dạng va chạm thông minh:
## - Cây: Dùng Cylinder bao quanh gốc để nhân vật di chuyển mượt mà, không vướng lá/cành
## - Đá: Dùng Convex polygon bao sát khối đá
static func _create_shape_for(item_name: String, mesh: Mesh) -> Array:
	if item_name.contains("Tree") or item_name.contains("Pine"):
		var cylinder := CylinderShape3D.new()
		cylinder.height = 2.0
		# Cây xoắn thân to hơn một chút
		cylinder.radius = 0.7 if item_name.contains("Twisted") else 0.5
		# Đặt cylinder cao từ mặt đất y = 0.0 lên y = 2.0 (tâm tại y = 1.0)
		var xform := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0))
		return [cylinder, xform, "Cylinder (bán kính %.2fm, cao %.1fm)" % [cylinder.radius, cylinder.height]]

	elif item_name.begins_with("Rock_"):
		var convex := mesh.create_convex_shape(true, true)
		return [convex, Transform3D.IDENTITY, "Convex Shape"]

	return [mesh.create_convex_shape(true, true), Transform3D.IDENTITY, "Convex Shape"]


## Scale mesh đồng đều theo hệ số factor (phóng to các đỉnh của từng surface)
static func _scale_mesh(src_mesh: Mesh, factor: float) -> ArrayMesh:
	var scaled := ArrayMesh.new()
	for s in range(src_mesh.get_surface_count()):
		var arrays := src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in range(verts.size()):
			verts[v] = verts[v] * factor
		arrays[Mesh.ARRAY_VERTEX] = verts
		scaled.add_surface_from_arrays(src_mesh.surface_get_primitive_type(s), arrays)
		var mat := src_mesh.surface_get_material(s)
		if mat:
			scaled.surface_set_material(s, mat)
	return scaled


## Đọc mesh từ file glTF, kèm VẬT LIỆU ĐANG DÙNG của từng phần
## (một số file đặt vật liệu trên MeshInstance thay vì trên mesh).
static func _load_mesh(path: String) -> Mesh:
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var root := scene.instantiate()
	var found := _find_mesh(root)
	var mesh: Mesh = null
	if found and found.mesh:
		mesh = found.mesh.duplicate() as Mesh
		for i in mesh.get_surface_count():
			var active := found.get_active_material(i)
			if active:
				mesh.surface_set_material(i, active)
	root.free()
	return mesh


static func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var result := _find_mesh(child)
		if result != null:
			return result
	return null


# =================== Shader khoét lỗ ===================

## Bản sao của mesh với mọi vật liệu được thay bằng shader khoét lỗ.
static func _make_see_through(mesh: Mesh) -> Mesh:
	var m := mesh.duplicate() as Mesh
	for i in m.get_surface_count():
		m.surface_set_material(i, _see_through_material(m.surface_get_material(i)))
	return m


## ShaderMaterial khoét lỗ giữ màu / texture / màu đỉnh / ngưỡng cắt của vật liệu gốc.
static func _see_through_material(src: Material) -> ShaderMaterial:
	if _see_through_cache.has(src):
		return _see_through_cache[src]
	var sm := ShaderMaterial.new()
	sm.shader = _see_through_shader
	var base := src as BaseMaterial3D
	if base:
		sm.set_shader_parameter(&"albedo_texture", base.albedo_texture)
		sm.set_shader_parameter(&"albedo_color", base.albedo_color)
		sm.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
		var scissor := base.alpha_scissor_threshold \
			if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0
		sm.set_shader_parameter(&"alpha_scissor", scissor)
	_see_through_cache[src] = sm
	return sm
