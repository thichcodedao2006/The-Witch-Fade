@tool
extends EditorScript
class_name BuildVillageFloors

## Tool tự động tạo MeshLibrary (.meshlib) và Scene (.tscn)
## cho các tấm sàn làng từ assets/meshes/village/03_Dungeon_Props_KayKit.
##
## CÁCH CHẠY TRONG GODOT:
## 1. Mở file này trong Script Editor của Godot.
## 2. Nhấn menu File | Run (hoặc phím tắt Ctrl + Shift + X).
## 3. Xem kết quả in ra ở panel Output phía dưới.

const SOURCE_DIR := "res://assets/meshes/village/03_Dungeon_Props_KayKit"
const OUTPUT_SCENE := "res://assets/meshes/village_floor_library.tscn"
const OUTPUT_MESHLIB := "res://assets/meshes/village_floor_library.meshlib"

# Khoảng cách xếp hàng trong scene để xem trực quan trong Editor
const SHELF_SPACING := 4.0
const SHELF_COLUMNS := 4


func _run() -> void:
	print("=== BẮT ĐẦU TẠO VILLAGE FLOOR MESHLIBRARY ===")
	build_library()


static func build_library() -> void:
	var dir := DirAccess.open(SOURCE_DIR)
	if dir == null:
		push_error("Không thể mở thư mục: %s" % SOURCE_DIR)
		return

	var files := dir.get_files()
	files.sort()

	var selected_files: Array[String] = []
	for file: String in files:
		if not file.ends_with(".fbx"):
			continue
		var base := file.get_basename()
		# Chỉ lấy floor_tile_small_* và floor_wood_*
		if base.begins_with("floor_tile_small") or base.begins_with("floor_wood"):
			selected_files.append(file)

	print("Tìm thấy %d file sàn phù hợp." % selected_files.size())

	var root := Node3D.new()
	root.name = "VillageFloorLibrary"

	var mesh_lib := MeshLibrary.new()
	var index := 0

	for file: String in selected_files:
		var item_name := file.get_basename()
		var fbx_path := SOURCE_DIR + "/" + file

		var scene: PackedScene = load(fbx_path)
		if scene == null:
			push_warning("Không tải được file: %s" % fbx_path)
			continue

		var inst: Node = scene.instantiate()
		var mesh_inst: MeshInstance3D = _find_mesh_node(inst)
		if mesh_inst == null or mesh_inst.mesh == null:
			push_warning("Không tìm thấy MeshInstance3D trong %s" % file)
			inst.free()
			continue

		# Nướng (Bake) transform 100x scale và xoay từ FBX vào hình học mesh
		var baked_mesh := _bake_transform_mesh(mesh_inst.mesh, mesh_inst.transform)
		baked_mesh.resource_name = item_name
		inst.free()

		# 1. Tạo MeshInstance3D trong Scene
		var instance := MeshInstance3D.new()
		instance.name = item_name
		instance.mesh = baked_mesh
		instance.position = Vector3(
			(index % SHELF_COLUMNS) * SHELF_SPACING,
			0.0,
			(index / SHELF_COLUMNS) * SHELF_SPACING
		)
		root.add_child(instance)
		instance.owner = root

		# 2. Tạo StaticBody3D và BoxShape3D chuẩn
		var is_large := item_name.contains("large")
		var box_size := Vector3(4.0, 0.15, 4.0) if is_large else Vector3(2.0, 0.15, 2.0)
		var box_offset := Vector3(0.0, -0.025, 0.0)

		var box_shape := BoxShape3D.new()
		box_shape.size = box_size

		var body := StaticBody3D.new()
		body.name = "StaticBody3D"
		instance.add_child(body)
		body.owner = root

		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = box_shape
		col.position = box_offset
		body.add_child(col)
		col.owner = root

		# 3. Đăng ký vào MeshLibrary
		var item_id := mesh_lib.get_last_unused_item_id()
		mesh_lib.create_item(item_id)
		mesh_lib.set_item_name(item_id, item_name)
		mesh_lib.set_item_mesh(item_id, baked_mesh)
		var shape_xform := Transform3D(Basis.IDENTITY, box_offset)
		mesh_lib.set_item_shapes(item_id, [box_shape, shape_xform])

		print("  [+] %-30s | Kích thước: %s | Collision: BoxShape" % [item_name, str(box_size)])
		index += 1

	# Lưu file Scene (.tscn)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUTPUT_SCENE)
	if err != OK:
		push_error("Lưu Scene thất bại: %s (Mã lỗi: %d)" % [OUTPUT_SCENE, err])
	else:
		print("Đã lưu Scene: %s" % OUTPUT_SCENE)

	# Lưu file MeshLibrary (.meshlib)
	var lib_err := ResourceSaver.save(mesh_lib, OUTPUT_MESHLIB)
	if lib_err != OK:
		push_error("Lưu MeshLibrary thất bại: %s (Mã lỗi: %d)" % [OUTPUT_MESHLIB, lib_err])
	else:
		print("Đã lưu MeshLibrary: %s" % OUTPUT_MESHLIB)

	root.free()
	print("=== HOÀN TẤT VỚI %d ITEM SÀN ===" % index)


## Áp dụng scale và rotation của FBX trực tiếp vào vertex của ArrayMesh
static func _bake_transform_mesh(src_mesh: Mesh, xform: Transform3D) -> ArrayMesh:
	var new_mesh := ArrayMesh.new()
	for s in range(src_mesh.get_surface_count()):
		var arrays: Array = src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()

		# Biến đổi đỉnh
		for i in range(verts.size()):
			verts[i] = xform * verts[i]
		arrays[Mesh.ARRAY_VERTEX] = verts

		# Biến đổi pháp tuyến
		if normals.size() == verts.size():
			var normal_basis: Basis = xform.basis.inverse().transposed()
			for i in range(normals.size()):
				normals[i] = (normal_basis * normals[i]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = normals

		var mat: Material = src_mesh.surface_get_material(s)
		new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat != null:
			new_mesh.surface_set_material(s, mat)
	return new_mesh


static func _find_mesh_node(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var res := _find_mesh_node(c)
		if res != null:
			return res
	return null
