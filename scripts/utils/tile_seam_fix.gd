class_name TileSeamFix
extends Node

## Tắt lặp texture (repeat) cho mọi vật liệu trong MeshLibrary của các GridMap con,
## để mép ô không lấy nhầm điểm ảnh ở mép đối diện (vệt đen/trắng giữa các ô).
## Chỉ đổi lúc chạy (bản trong bộ nhớ), không ghi file.

## Bỏ qua vật liệu có uv1_scale khác 1 (texture cố ý lặp nhiều lần trên một mặt).
@export var skip_scaled_uv := true
## Tắt đổ bóng cho các ô gần như phẳng (đất, đường, nước…) — chúng vẫn NHẬN bóng bình thường.
@export var flat_tiles_no_shadow := true
## Ô có chiều cao mesh (m) nhỏ hơn hoặc bằng giá trị này được coi là phẳng.
@export var flat_height := 0.35

func _ready() -> void:
	if flat_tiles_no_shadow:
		_disable_flat_tile_shadows()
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

func _disable_flat_tile_shadows() -> void:
	var gms: Array[GridMap] = []
	for n in find_children("*", "GridMap", true, false):
		if (n as GridMap).mesh_library:
			gms.append(n)
	# Tạm tháo MeshLibrary ra để GridMap chỉ dựng lại 1 lần (không dựng lại sau mỗi ô bị đổi)
	var saved := {}
	for gm in gms:
		saved[gm] = gm.mesh_library
		gm.mesh_library = null
	var done := {}
	for gm in gms:
		var lib: MeshLibrary = saved[gm]
		if done.has(lib):
			continue
		done[lib] = true
		for id in lib.get_item_list():
			var mesh := lib.get_item_mesh(id)
			if mesh == null:
				continue
			var h := mesh.get_aabb().size.y * lib.get_item_mesh_transform(id).basis.get_scale().y
			if h <= flat_height:
				lib.set_item_mesh_cast_shadow(id, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	for gm in gms:
		gm.mesh_library = saved[gm]
