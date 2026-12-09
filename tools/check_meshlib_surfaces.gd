@tool
extends EditorScript

## Chỉ đọc: in số surface (lệnh vẽ) và số vật liệu thật của từng item trong meshlib.
const LIB_PATH := "res://assets/meshes/map_object_library.meshlib"

func _run() -> void:
	var lib := load(LIB_PATH) as MeshLibrary
	for id in lib.get_item_list():
		var m := lib.get_item_mesh(id)
		if m == null:
			continue
		var mats := {}
		for s in m.get_surface_count():
			mats[m.surface_get_material(s)] = true
		print("%-24s surfaces = %3d | vật liệu = %2d" % [lib.get_item_name(id), m.get_surface_count(), mats.size()])
