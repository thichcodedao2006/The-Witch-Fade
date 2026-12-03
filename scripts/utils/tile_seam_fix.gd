class_name TileSeamFix
extends Node

## Tắt lặp texture (repeat) cho mọi vật liệu trong MeshLibrary của các GridMap con,
## để mép ô không lấy nhầm điểm ảnh ở mép đối diện (vệt đen/trắng giữa các ô).
## Chỉ đổi lúc chạy (bản trong bộ nhớ), không ghi file.

## Bỏ qua vật liệu có uv1_scale khác 1 (texture cố ý lặp nhiều lần trên một mặt).
@export var skip_scaled_uv := true

func _ready() -> void:
	var seen := {}
	for gm in find_children("*", "GridMap", true, false):
		var lib := (gm as GridMap).mesh_library
		if lib == null:
			continue
		for id in lib.get_item_list():
			var mesh := lib.get_item_mesh(id)
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				_fix(mesh.surface_get_material(s), seen)

func _fix(mat: Material, seen: Dictionary) -> void:
	if mat == null or seen.has(mat):
		return
	seen[mat] = true
	if mat is BaseMaterial3D:
		var m := mat as BaseMaterial3D
		if not (skip_scaled_uv and not m.uv1_scale.is_equal_approx(Vector3.ONE)):
			m.texture_repeat = false
	if mat.next_pass:
		_fix(mat.next_pass, seen)
