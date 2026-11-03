@tool
extends EditorScript

## Builds assets/meshes/map_object_library.meshlib — the MeshLibrary used by the
## "GridMap/MapObjects" GridMap in levels/level1/Wood.tscn (trees, houses, well, stalls).
##
## The item list lives in res://tools/map_objects.json. tools/wood_map/gen_wood_map.py reads the
## same file to place cells, so item ids always match. Add new items at the END of the list.
##
## Per item:
##   tree     → mesh (assets/meshes/trees/*.tres) scaled by `scale`; optional `tint` swaps the
##              leaf texture for the white mask and colours it (withered / half-withered leaves).
##              Collision: one cylinder around the trunk.
##   building → every MeshInstance3D of `scene` merged into one ArrayMesh (materials kept).
##              Collision: one box from the merged AABB, shrunk by `collision_shrink`.
##   ramp     → wedge built here and saved to `save_to` (.tres): slope `rise` m over `run` m, `width` m
##              wide. Local +Z points downhill; the top edge sits at z = `face_z` (against the cliff
##              face) with a flat `lip` onto the upper floor. Collision: the same wedge (convex).
##   bridge   → one 2 m deck tile with side rails, saved to `save_to` (.tres); tiles line up along
##              local Z. Collision: deck box + two rail boxes.
##
## Khoét lỗ (see-through): tree và building mặc định dùng shader see_through_env (giữ màu, texture,
## UV, ngưỡng cắt của vật liệu gốc). Ghi đè từng item bằng "see_through": true / false trong JSON.
##
## To run: open this file in the Script Editor and press File | Run (Ctrl + Shift + X).

const SPEC_PATH := "res://tools/map_objects.json"
const OUTPUT := "res://assets/meshes/map_object_library.meshlib"
const TRUNK_HEIGHT := 5.0

const SEE_THROUGH_SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"
## Loại item mặc định dùng shader khoét lỗ.
const SEE_THROUGH_KINDS := ["tree", "building"]
## Kích thước lỗ (theo chiều cao màn hình) áp cho mọi vật liệu khoét lỗ. Đổi rồi chạy lại script.
const CUTOUT_RADIUS := 0.2
const CUTOUT_SOFTNESS := 0.06
## 0 = khoét hẳn, > 0 = mờ bằng hạt (0.3 = còn 30%).
const MIN_OPACITY := 0.0

var _see_through_shader: Shader
## Vật liệu gốc -> ShaderMaterial khoét lỗ (dùng chung để GridMap vẫn gộp lệnh vẽ).
var _see_through_cache: Dictionary = {}


func _run() -> void:
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	if typeof(spec) != TYPE_DICTIONARY:
		push_error("Không đọc được %s" % SPEC_PATH)
		return

	_see_through_cache.clear()
	_see_through_shader = load(SEE_THROUGH_SHADER_PATH) if ResourceLoader.exists(SEE_THROUGH_SHADER_PATH) else null
	if _see_through_shader == null:
		push_warning("Không tìm thấy shader %s, dùng vật liệu gốc" % SEE_THROUGH_SHADER_PATH)

	var leaf_mask: Texture2D = load(spec["leaf_mask"])
	var items: Array = spec["items"]
	var lib := MeshLibrary.new()

	for id in items.size():
		var item: Dictionary = items[id]
		var item_scale := float(item.get("scale", 1.0))
		var mesh: Mesh
		var shapes: Array = []

		if item["kind"] == "tree":
			mesh = load(item["mesh"])
			if mesh == null:
				push_error("%s: không load được %s" % [item["name"], item["mesh"]])
				continue
			if item.has("tint"):
				mesh = _tinted(mesh, item["tint"], leaf_mask)
			var trunk := CylinderShape3D.new()
			trunk.radius = float(item.get("trunk_radius", 0.3)) * item_scale
			trunk.height = TRUNK_HEIGHT
			shapes = [trunk, Transform3D(Basis(), Vector3(0, TRUNK_HEIGHT * 0.5, 0))]
		elif item["kind"] == "ramp":
			var ramp := _build_ramp(item)
			mesh = ramp[0]
			shapes = [ramp[1], Transform3D()]
		elif item["kind"] == "bridge":
			var bridge := _build_bridge(item)
			mesh = bridge[0]
			shapes = bridge[1]
		else:
			var scene: PackedScene = load(item["scene"])
			if scene == null:
				push_error("%s: không load được %s" % [item["name"], item["scene"]])
				continue
			mesh = _merge_scene(scene)
			var aabb := mesh.get_aabb()
			var box := BoxShape3D.new()
			var shrink := float(item.get("collision_shrink", 0.9))
			box.size = Vector3(aabb.size.x * shrink, aabb.size.y, aabb.size.z * shrink) * item_scale
			shapes = [box, Transform3D(Basis(), aabb.get_center() * item_scale)]

		# Khoét lỗ: theo loại, hoặc theo "see_through" của item trong JSON
		var see_through := bool(item.get("see_through", item["kind"] in SEE_THROUGH_KINDS))
		see_through = see_through and _see_through_shader != null
		if see_through:
			mesh = _make_see_through(mesh)

		lib.create_item(id)
		lib.set_item_name(id, item["name"])
		lib.set_item_mesh(id, mesh)
		lib.set_item_mesh_transform(id, Transform3D(Basis().scaled(Vector3.ONE * item_scale), Vector3.ZERO))
		lib.set_item_shapes(id, shapes)
		print("  %2d  %-28s %s%s" % [id, item["name"], mesh.get_aabb().size * item_scale,
			"  | khoét lỗ" if see_through else ""])

	lib.take_over_path(OUTPUT)                    # thay bản cũ đang nằm trong bộ nhớ của editor
	var error := ResourceSaver.save(lib, OUTPUT)
	if error != OK:
		push_error("Lưu %s thất bại: %d" % [OUTPUT, error])
		return
	print("Đã dựng %s với %d item" % [OUTPUT, items.size()])
	EditorInterface.get_resource_filesystem().scan()


## Copy of `source` whose leaf surfaces use the white leaf mask tinted with `tint`.
func _tinted(source: Mesh, tint: Array, leaf_mask: Texture2D) -> Mesh:
	var mesh := source.duplicate() as Mesh
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or not material.resource_name.begins_with("Leaves"):
			continue
		var leaves := material.duplicate() as StandardMaterial3D
		leaves.albedo_texture = leaf_mask
		leaves.albedo_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
		mesh.surface_set_material(surface, leaves)
	return mesh


## Merges every MeshInstance3D in `scene` into one ArrayMesh, in the scene root's space.
func _merge_scene(scene: PackedScene) -> ArrayMesh:
	var root := scene.instantiate()
	var merged := ArrayMesh.new()
	_collect(root, root, merged)
	root.free()
	return merged


func _collect(node: Node, root: Node, merged: ArrayMesh) -> void:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		var xform := _transform_to_root(mesh_instance, root)
		for surface in mesh_instance.mesh.get_surface_count():
			var surface_tool := SurfaceTool.new()
			surface_tool.append_from(mesh_instance.mesh, surface, xform)
			var material := mesh_instance.get_active_material(surface)
			if material != null:
				surface_tool.set_material(material)
			surface_tool.commit(merged)
	for child in node.get_children():
		_collect(child, root, merged)


func _transform_to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := node.transform
	var parent := node.get_parent()
	while parent != null and parent != root:
		var parent_3d := parent as Node3D
		if parent_3d != null:
			xform = parent_3d.transform * xform
		parent = parent.get_parent()
	return xform


# ---------------------------------------------------------------- khoét lỗ

## Bản sao của mesh với vật liệu được thay bằng shader khoét lỗ.
## Không sửa mesh gốc (các file .tres trong assets/meshes/trees giữ nguyên).
func _make_see_through(source: Mesh) -> Mesh:
	var mesh := source.duplicate() as Mesh
	for surface in mesh.get_surface_count():
		var converted := _see_through_material(mesh.surface_get_material(surface))
		if converted:
			mesh.surface_set_material(surface, converted)
	return mesh


## ShaderMaterial khoét lỗ giữ màu / texture / UV / màu đỉnh / ngưỡng cắt của vật liệu gốc.
## Trả về null (giữ vật liệu gốc) khi shader không hỗ trợ: không phải BaseMaterial3D,
## triplanar, hoặc billboard.
func _see_through_material(src: Material) -> ShaderMaterial:
	if _see_through_cache.has(src):
		return _see_through_cache[src]

	var base := src as BaseMaterial3D
	var reason := ""
	if base == null:
		reason = "không phải StandardMaterial (%s)" % (src.get_class() if src else "trống")
	elif base.uv1_triplanar:
		reason = "triplanar"
	elif base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		reason = "billboard"
	if reason != "":
		push_warning("Giữ vật liệu gốc %s: %s" % [src.resource_name if src else "?", reason])
		_see_through_cache[src] = null
		return null

	var sm := ShaderMaterial.new()
	sm.shader = _see_through_shader
	sm.set_shader_parameter(&"albedo_texture", base.albedo_texture)
	sm.set_shader_parameter(&"albedo_color", base.albedo_color)
	sm.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
	sm.set_shader_parameter(&"uv1_scale", base.uv1_scale)
	sm.set_shader_parameter(&"uv1_offset", base.uv1_offset)
	sm.set_shader_parameter(&"alpha_scissor", _scissor_of(base))
	_see_through_cache[src] = sm
	print("      vật liệu %-20s → khoét lỗ (cắt alpha %.2f)" % [base.resource_name, _scissor_of(base)])
	return sm

## Ngưỡng cắt alpha: Alpha Scissor dùng ngưỡng của nó; các chế độ trong suốt khác
## (Alpha, Alpha Hash, Depth Pre-Pass) đổi thành cắt ở 0.5 để lá cây không bị vẽ đặc.
func _scissor_of(base: BaseMaterial3D) -> float:
	match base.transparency:
		BaseMaterial3D.TRANSPARENCY_DISABLED:
			return 0.0
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			return base.alpha_scissor_threshold
		_:
			return 0.5

# ---------------------------------------------------------------- dốc / cầu tự dựng

func _triplanar_material(texture_path: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(texture_path)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Adds a quad (a, b, c, d in order around the face) with an explicit normal.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)


func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return center + Vector3(x * h.x, y * h.y, z * h.z)
	_quad(st, p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), Vector3.UP)
	_quad(st, p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(-1, -1, -1), Vector3.DOWN)
	_quad(st, p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), Vector3.BACK)
	_quad(st, p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1), Vector3.FORWARD)
	_quad(st, p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1), Vector3.RIGHT)
	_quad(st, p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), Vector3.LEFT)


func _save_mesh(mesh: ArrayMesh, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_CHANGE_PATH)
	if error != OK:
		push_error("Lưu %s thất bại: %d" % [path, error])


## Returns [ArrayMesh, ConvexPolygonShape3D].
func _build_ramp(item: Dictionary) -> Array:
	var w := float(item["width"]) * 0.5
	var rise := float(item["rise"])
	var top_z := float(item["face_z"])
	var bottom_z := top_z + float(item["run"])
	var back_z := top_z - float(item["lip"])
	var slope_normal := Vector3(0, float(item["run"]), rise).normalized()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_triplanar_material(item["texture"]))
	_quad(st, Vector3(-w, rise, back_z), Vector3(w, rise, back_z), Vector3(w, rise, top_z), Vector3(-w, rise, top_z), Vector3.UP)
	_quad(st, Vector3(-w, rise, top_z), Vector3(w, rise, top_z), Vector3(w, 0, bottom_z), Vector3(-w, 0, bottom_z), slope_normal)
	_quad(st, Vector3(w, 0, back_z), Vector3(w, rise, back_z), Vector3(-w, rise, back_z), Vector3(-w, 0, back_z), Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		var x := w * side
		var n := Vector3(side, 0, 0)
		_quad(st, Vector3(x, 0, back_z), Vector3(x, rise, back_z), Vector3(x, rise, top_z), Vector3(x, 0, top_z), n)
		for v: Vector3 in [Vector3(x, 0, top_z), Vector3(x, rise, top_z), Vector3(x, 0, bottom_z)]:
			st.set_normal(n)
			st.set_uv(Vector2(v.z, v.y))
			st.add_vertex(v)
	var mesh := st.commit()
	_save_mesh(mesh, item["save_to"])

	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
		Vector3(-w, rise, back_z), Vector3(w, rise, back_z), Vector3(-w, rise, top_z), Vector3(w, rise, top_z),
		Vector3(-w, 0, bottom_z), Vector3(w, 0, bottom_z), Vector3(-w, 0, back_z), Vector3(w, 0, back_z),
	])
	return [mesh, shape]


## Returns [ArrayMesh, shapes array (shape, transform, …)].
func _build_bridge(item: Dictionary) -> Array:
	var width := float(item["width"])
	var length := float(item["length"])
	var thick := float(item["thickness"])
	var top := float(item["top"])
	var rail_h := float(item["rail_height"])
	var rail_x := width * 0.5 - 0.1

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_triplanar_material(item["texture"]))
	var deck_center := Vector3(0, top - thick * 0.5, 0)
	_box(st, deck_center, Vector3(width, thick, length))
	for side: float in [-1.0, 1.0]:
		_box(st, Vector3(rail_x * side, top + rail_h * 0.5, 0), Vector3(0.15, rail_h, 0.15))          # cột
		_box(st, Vector3(rail_x * side, top + rail_h - 0.06, 0), Vector3(0.12, 0.12, length))         # tay vịn
	var mesh := st.commit()
	_save_mesh(mesh, item["save_to"])

	var deck := BoxShape3D.new()
	deck.size = Vector3(width, thick, length)
	var rail := BoxShape3D.new()
	rail.size = Vector3(0.2, rail_h, length)
	var shapes: Array = [deck, Transform3D(Basis(), deck_center)]
	for side: float in [-1.0, 1.0]:
		shapes.append(rail)
		shapes.append(Transform3D(Basis(), Vector3(rail_x * side, top + rail_h * 0.5, 0)))
	return [mesh, shapes]
