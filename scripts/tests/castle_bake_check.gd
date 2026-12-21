extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/castle_bake_check.gd
# Lâu đài gộp mảnh (LauDai_02_ThanhLuyTron_gop.scn) phải giống hệt prefab gốc: cùng vật liệu, cùng hình
# (số tam giác, diện tích, tâm theo từng vật liệu), cửa cổng và va chạm giữ nguyên, mà ít lệnh vẽ hơn nhiều.
# So lại từ prefab gốc mỗi lần chạy, nên sửa prefab mà quên chạy lại công cụ gộp thì test này hỏng:
#   godot --headless --path . -s res://tools/mesh_bake/bake_static_meshes.gd -- <prefab gốc> <scene gộp>
const SRC := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/03_Prefab_Godot/LauDai/LauDai_02_ThanhLuyTron.tscn"
const OUT := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/03_Prefab_Godot/LauDai/LauDai_02_ThanhLuyTron_gop.scn"
const WOOD := "res://levels/level1/wood.tscn"
const GATE_DOOR := "res://scenes/objects/drawbridge/castle_gate_door.tscn"
## Bản gốc tốn khoảng 1.038 lệnh vẽ ở Mộc Thành; bản gộp mỗi vật liệu một mảnh.
const MAX_SURFACES := 64
const BAKE := "res://tools/mesh_bake/bake_static_meshes.gd"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _run() -> void:
	_check(ResourceLoader.exists(OUT), "có scene lâu đài gộp")
	var wood := FileAccess.get_file_as_string(WOOD)
	_check(wood.contains('path="%s"' % OUT), "wood.tscn dùng lâu đài gộp")
	_check(not wood.contains('path="%s"' % SRC), "wood.tscn không còn dùng prefab gốc")
	if not ResourceLoader.exists(OUT):
		_finish()
		return
	var src := (load(SRC) as PackedScene).instantiate() as Node3D
	var out := (load(OUT) as PackedScene).instantiate() as Node3D
	_check(out.name == src.name, "giữ tên gốc của lâu đài (%s)" % out.name)
	_flat_normal_convention()
	_same_geometry(src, out)
	_same_kept_nodes(src, out)
	src.free()
	out.free()
	_finish()


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)


func _same_geometry(src: Node3D, out: Node3D) -> void:
	var a := _stats(src)
	var b := _stats(out)
	var surfaces := 0
	for n in _all(out):
		if n is MeshInstance3D:
			surfaces += (n as MeshInstance3D).mesh.get_surface_count()
	_check(surfaces > 0 and surfaces <= MAX_SURFACES, "bản gộp có %d mảnh vẽ (tối đa %d)" % [surfaces, MAX_SURFACES])
	# Tường mới (có pháp tuyến) và tháp của bộ kit (không có) cùng vật liệu thì phải chung một lệnh vẽ.
	var tower_surfaces := 0
	for n in _all(out):
		if n is MeshInstance3D:
			for s in (n as MeshInstance3D).mesh.get_surface_count():
				var m := (n as MeshInstance3D).mesh.surface_get_material(s) as BaseMaterial3D
				if m != null and m.albedo_texture != null and m.albedo_texture.resource_path.ends_with("TWF_Castle_Tower_2_0.png"):
					tower_surfaces += 1
	_check(tower_surfaces == 1, "tháp và tường mới chung một mảnh vẽ (%d mảnh)" % tower_surfaces)
	_check(a.size() == b.size(), "cùng số vật liệu (%d / %d)" % [a.size(), b.size()])
	var bad: Array[String] = []
	for key in a:
		var x: Array = a[key]
		var y: Array = b.get(key, [0, 0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		var area: float = maxf(x[1], 1e-9)
		var shape_ok: bool = x[0] == y[0] and absf(x[1] - y[1]) <= 1e-4 * maxf(x[1], 1.0) \
			and (x[2] / area).distance_to(y[2] / maxf(y[1], 1e-9)) <= 0.01
		var normal_ok: bool = (x[3] - y[3]).length() <= 1e-3 * area
		var winding_ok: bool = (x[4] - y[4]).length() <= 1e-3 * area
		if not (shape_ok and normal_ok and winding_ok):
			bad.append("%s: %d tam giác %.2f m² / %d tam giác %.2f m²%s%s" % [str(key).get_slice("|", 1), x[0], x[1], y[0], y[1],
				"" if normal_ok else ", lệch pháp tuyến", "" if winding_ok else ", lệch chiều mặt"])
	_check(bad.is_empty(), "mỗi vật liệu cùng số tam giác, diện tích, tâm hình, pháp tuyến và chiều mặt%s" % ("" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 5))))


## Hướng mặt phẳng của công cụ gộp phải trùng quy ước của Godot: so với hướng mặt Godot lưu sẵn trong BoxMesh.
## Sai dấu thì mặt hướng nắng của tháp và tường bị tối.
func _flat_normal_convention() -> void:
	var bake: GDScript = load(BAKE)
	var ok := bake.has_method("flat_normal")
	if ok:
		var arrays := BoxMesh.new().get_mesh_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var nv: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var n: Vector3 = bake.call("flat_normal", v[idx[i]], v[idx[i + 1]], v[idx[i + 2]])
			ok = ok and n.dot(nv[idx[i]]) > 0.999
	_check(ok, "quy ước chiều mặt: flat_normal trùng hướng mặt Godot của BoxMesh")


## Mảnh không có hướng mặt (bộ tường thành) được công cụ gộp gán hướng mặt phẳng theo chiều đỉnh của từng tam giác.
static func _flat(p0: Vector3, p1: Vector3, p2: Vector3) -> Vector3:
	return (p2 - p0).cross(p1 - p0).normalized()


## Theo từng vật liệu, tọa độ tính theo gốc lâu đài: [số tam giác, tổng diện tích, tổng (tâm × diện tích),
## tổng (pháp tuyến trung bình của 3 đỉnh × diện tích), tổng vector diện tích theo thứ tự đỉnh (chiều mặt)].
func _stats(root: Node3D) -> Dictionary:
	var out := {}
	for n in _all(root):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var xf := _local_xform(mi, root)
		var nb := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx := PackedInt32Array(arrays[Mesh.ARRAY_INDEX]) if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var nv: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var key := _mat_key(mi.get_active_material(s))
			var e: Array = out.get(key, [0, 0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
			for i in range(0, idx.size(), 3):
				var p0 := xf * v[idx[i]]
				var p1 := xf * v[idx[i + 1]]
				var p2 := xf * v[idx[i + 2]]
				var cross := (p1 - p0).cross(p2 - p0) * 0.5
				var area := cross.length()
				var tri_n := _flat(p0, p1, p2)
				if not nv.is_empty():
					tri_n = ((nb * nv[idx[i]]).normalized() + (nb * nv[idx[i + 1]]).normalized() + (nb * nv[idx[i + 2]]).normalized()) / 3.0
				e[0] += 1
				e[1] += area
				e[2] += (p0 + p1 + p2) / 3.0 * area
				e[3] += tri_n * area
				e[4] += cross
			out[key] = e
	return out


## Hai vật liệu cùng khóa khi mọi thuộc tính được lưu đều bằng nhau (ảnh so theo đường dẫn file).
func _mat_key(m: Material) -> String:
	if m == null:
		return "<không vật liệu>|-"
	var parts := PackedStringArray([m.get_class(), m.resource_name])
	for p in m.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE == 0 or p.name in ["resource_name", "resource_local_to_scene", "script"]:
			continue
		var v: Variant = m.get(p.name)
		if v is Resource:
			v = (v as Resource).resource_path if not (v as Resource).resource_path.is_empty() else (v as Resource).get_class()
		parts.append("%s=%s" % [p.name, v])
	return "|".join(parts)


func _same_kept_nodes(src: Node3D, out: Node3D) -> void:
	var door := out.get_node_or_null("CastleGateDoor") as Node3D
	_check(door != null and door.scene_file_path == GATE_DOOR, "cửa cổng vẫn là scene castle_gate_door.tscn")
	if door:
		_check(door.transform.is_equal_approx((src.get_node("CastleGateDoor") as Node3D).transform), "cửa cổng giữ vị trí")
	var a := src.get_node("CastleCollisions") as StaticBody3D
	var b := out.get_node_or_null("CastleCollisions") as StaticBody3D
	_check(b != null, "còn khối va chạm CastleCollisions")
	if b == null:
		return
	_check(a.collision_layer == b.collision_layer and a.collision_mask == b.collision_mask, "va chạm giữ lớp và mặt nạ")
	_check(a.get_child_count() == b.get_child_count(), "đủ %d hình va chạm" % a.get_child_count())
	var same := true
	for c in a.get_children():
		var d := b.get_node_or_null(NodePath(c.name)) as CollisionShape3D
		var box_a := (c as CollisionShape3D).shape as BoxShape3D
		same = same and d != null and d.transform.is_equal_approx((c as CollisionShape3D).transform) \
			and d.shape is BoxShape3D and (d.shape as BoxShape3D).size.is_equal_approx(box_a.size)
	_check(same, "mỗi hình va chạm giữ vị trí và kích thước")


func _local_xform(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _all(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out
