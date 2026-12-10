## Loại mặt đất dưới chân, để chọn tiếng bước chân.
## Bắn tia xuống lớp world → khối GridMap ở ô đó → tên khối → nhóm (grass / dirt / cement / dungeon).
## Ô chuyển tiếp (nửa cỏ nửa lối đi) tính theo phần lối đi vì nó chiếm phần lớn ô.
## Cả khu một loại (vd. tổ ong): đặt metadata "footstep_surface" ở node gốc của scene khu.
class_name FootstepSurface
extends RefCounted

const DEFAULT := &"dirt"
const META_OVERRIDE := &"footstep_surface"

## Tiền tố tên khối → loại. Xét từ trên xuống, gặp cái đầu tiên khớp thì dùng
## (tiền tố dài / cụ thể đặt trước: "San_CoDat_" phải đứng trước "San_Co").
const RULES := [
	# HeMoc_DiaHinh_v2 – ô chuyển tiếp
	["San_CoDat_", &"dirt"], ["San_CoGach_", &"cement"], ["San_CoDa_", &"cement"],
	["San_CoToiCo_", &"grass"], ["San_CoToiCat_", &"dirt"],
	# HeMoc_DiaHinh_v2 – nền, vách
	["San_Co", &"grass"], ["San_Dat", &"dirt"], ["San_Cat", &"dirt"],
	["San_DuongGach", &"cement"], ["San_DuongDa", &"cement"], ["San_DaPhien", &"cement"],
	["VachTren", &"grass"], ["VachDuoi", &"grass"], ["VachCat", &"dirt"],
	# drought_world_v2
	["drought_floor_", &"dirt"],          # cát, lối đất
	["floor_ground", &"grass"],           # Co_01..04
	["floor_path", &"cement"],            # đường đá cuội (CoDa_*)
	# village_floor_library
	["floor_tile", &"cement"], ["floor_wood", &"cement"],
]

static var _cache: Dictionary = {}      # "mesh_library id:item" → loại

static func detect(from: Node3D, mask: int) -> StringName:
	var scene := from.get_tree().current_scene
	if scene and scene.has_meta(META_OVERRIDE):
		return StringName(scene.get_meta(META_OVERRIDE))
	var feet := from.global_position
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.4, feet + Vector3.DOWN * 1.2, mask)
	var hit := from.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider is GridMap):
		return DEFAULT
	var gm := hit.collider as GridMap
	if gm.mesh_library == null:
		return DEFAULT
	# Lùi vào trong khối một chút để không rơi đúng ranh giới ô phía trên.
	var p: Vector3 = hit.position - (hit.normal as Vector3) * 0.05
	var item := gm.get_cell_item(gm.local_to_map(gm.to_local(p)))
	if item == GridMap.INVALID_CELL_ITEM:
		return DEFAULT
	var key := "%d:%d" % [gm.mesh_library.get_instance_id(), item]
	if not _cache.has(key):
		_cache[key] = _classify(gm.mesh_library.get_item_name(item))
	return _cache[key]

static func _classify(item_name: String) -> StringName:
	for r in RULES:
		if item_name.begins_with(r[0]):
			return r[1]
	return DEFAULT
