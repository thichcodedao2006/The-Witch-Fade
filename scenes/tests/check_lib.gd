@tool
extends SceneTree

func _init() -> void:
	var f := FileAccess.open("res://scenes/tests/lib_info.txt", FileAccess.WRITE)
	var lib: MeshLibrary = load("res://assets/meshes/object_library.meshlib")
	if lib == null:
		f.store_line("Failed to load meshlib")
		f.close()
		quit()
		return
	var item_list = lib.get_item_list()
	f.store_line("Item count: %d" % item_list.size())
	for id in item_list:
		f.store_line("ID: %d Name: %s Mesh: %s" % [id, lib.get_item_name(id), str(lib.get_item_mesh(id) != null)])
	f.close()
	quit()
