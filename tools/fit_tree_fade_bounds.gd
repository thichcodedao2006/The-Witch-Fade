@tool
extends EditorScript

## Chạy 1 lần: Script Editor → File → Run (Ctrl+Shift+X). SAO LƯU các .meshlib trước.
## Đo tán lá của từng cây trong các MeshLibrary, ghi occluder_center / bottom / top / radius
## vào ShaderMaterial (see_through_env) của cây đó. Chạy lại an toàn: ghi đè cùng giá trị.
## Chạy lại tool này mỗi khi dựng lại meshlib bằng build_map_object_library / build_nature_objects.

const LIBRARIES := [
	"res://assets/meshes/map_object_library.meshlib",
	"res://assets/meshes/object_library.meshlib",
	"res://assets/meshes/foliage_library.meshlib",
]
const SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"
## Chỉ chỉnh cây. Nhà và vật khác giữ nguyên (đã có SeeThroughZone).
const TREE_PREFIXES := ["CommonTree", "DeadTree", "Pine", "TwistedTree"]
## Cây chỉ có một mặt (DeadTree không có lá): phần trên mức này của chiều cao được coi là phần che.
const BARE_TREE_BOTTOM := 0.35
## Nới bán kính cho mép tán khỏi hụt (mét ở tỉ lệ 1 của mesh).
const RADIUS_MARGIN := 0.2

func _run() -> void:
	var shader := load(SHADER_PATH) as Shader
	for path in LIBRARIES:
		if not ResourceLoader.exists(path):
			push_warning("Bỏ qua, không có: " + path)
			continue
		var lib := load(path) as MeshLibrary
		var fitted := {}    # ShaderMaterial -> params
		for id in lib.get_item_list():
			var item_name := lib.get_item_name(id)
			if not _is_tree(item_name):
				continue
			var mesh := lib.get_item_mesh(id)
			if mesh == null:
				continue
			var params := _fit(mesh)
			print("  %-28s %s" % [item_name, params])
			for s in mesh.get_surface_count():
				var mat := mesh.surface_get_material(s) as ShaderMaterial
				if mat == null or mat.shader != shader:
					continue
				if fitted.has(mat) and fitted[mat]["occluder_radius"] > params["occluder_radius"]:
					push_warning("%s: material dùng chung với cây khác, giữ bộ số tán lớn hơn" % item_name)
					continue
				fitted[mat] = params
		for mat in fitted:
			for key in fitted[mat]:
				(mat as ShaderMaterial).set_shader_parameter(key, fitted[mat][key])
		var err := ResourceSaver.save(lib, path)
		print("%s: %d material (%s)" % [path, fitted.size(), "OK" if err == OK else "LỖI %d" % err])

func _is_tree(item_name: String) -> bool:
	for prefix in TREE_PREFIXES:
		if item_name.contains(prefix):
			return true
	return false

func _fit(mesh: Mesh) -> Dictionary:
	var canopy := mesh.get_aabb()
	var bottom := canopy.position.y + canopy.size.y * BARE_TREE_BOTTOM
	if mesh.get_surface_count() > 1:
		# Tán lá = mặt có đáy cao nhất (thân cây chạm đất).
		var best_y := -INF
		for s in mesh.get_surface_count():
			var box := _surface_aabb(mesh, s)
			if box.position.y > best_y:
				best_y = box.position.y
				canopy = box
		bottom = canopy.position.y
	var center := canopy.get_center()
	return {
		"occluder_center": Vector2(center.x, center.z),
		"occluder_bottom": bottom,
		"occluder_top": canopy.end.y,
		"occluder_radius": maxf(canopy.size.x, canopy.size.z) * 0.5 + RADIUS_MARGIN,
	}

func _surface_aabb(mesh: Mesh, s: int) -> AABB:
	var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return AABB()
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	return box
