@tool
extends EditorScript

## Appends WoodenFence (0°) and WoodenFence_45 (45°) to the existing
## res://assets/meshes/map_object_library.meshlib without overwriting existing items
## (like BridgeDeck, BridgePillar, Nha_01..05).
##
## To run: open in Godot Script Editor and press File -> Run (Ctrl + Shift + X).

const LIB_PATH := "res://assets/meshes/map_object_library.meshlib"
const FENCE_SCENE_PATH := "res://scenes/village/wooden_fence.tscn"


func _run() -> void:
	var lib: MeshLibrary = load(LIB_PATH)
	if lib == null:
		push_error("Không load được %s" % LIB_PATH)
		return

	var scene: PackedScene = load(FENCE_SCENE_PATH)
	if scene == null:
		push_error("Không load được %s" % FENCE_SCENE_PATH)
		return

	var mesh := _merge_scene(scene)
	var aabb := mesh.get_aabb()

	_add_or_update_fence(lib, "WoodenFence", mesh, aabb, 0.0)
	_add_or_update_fence(lib, "WoodenFence_45", mesh, aabb, 45.0)

	lib.take_over_path(LIB_PATH)
	var err := ResourceSaver.save(lib, LIB_PATH)
	if err != OK:
		push_error("Lưu %s thất bại: %d" % [LIB_PATH, err])
		return

	print("Đã cập nhật %s (tổng %d items)" % [LIB_PATH, lib.get_item_list().size()])
	EditorInterface.get_resource_filesystem().scan()


func _add_or_update_fence(lib: MeshLibrary, item_name: String, mesh: Mesh, aabb: AABB, deg_y: float) -> void:
	var id := lib.find_item_by_name(item_name)
	if id == -1:
		id = lib.get_last_unused_item_id()
		lib.create_item(id)
		lib.set_item_name(id, item_name)

	var rot_basis := Basis(Vector3.UP, deg_to_rad(deg_y))
	var box := BoxShape3D.new()
	box.size = Vector3(aabb.size.x, maxf(aabb.size.y, 0.9), maxf(aabb.size.z, 0.25))

	lib.set_item_mesh(id, mesh)
	lib.set_item_mesh_transform(id, Transform3D(rot_basis, Vector3.ZERO))
	lib.set_item_shapes(id, [box, Transform3D(rot_basis, rot_basis * aabb.get_center())])
	print("  id=%d  %s (rot_y=%.0f°)" % [id, item_name, deg_y])


func _merge_scene(scene: PackedScene) -> ArrayMesh:
	var root := scene.instantiate()
	var merged := ArrayMesh.new()
	_collect(root, root, merged)
	root.free()
	return merged


func _collect(node: Node, root: Node, merged: ArrayMesh) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		var xform := _transform_to_root(mi, root)
		for surface in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(mi.mesh, surface, xform)
			var mat := mi.get_active_material(surface)
			if mat != null:
				st.set_material(mat)
			st.commit(merged)
	for child in node.get_children():
		_collect(child, root, merged)


func _transform_to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := node.transform
	var parent := node.get_parent()
	while parent != null and parent != root:
		var p3d := parent as Node3D
		if p3d != null:
			xform = p3d.transform * xform
		parent = parent.get_parent()
	return xform
