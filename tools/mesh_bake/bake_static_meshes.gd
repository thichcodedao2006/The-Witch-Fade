extends SceneTree
## Gộp các mảnh mô hình tĩnh của một scene thành mỗi vật liệu một mảnh, để giảm lệnh vẽ (nặng nhất trên web).
## Chạy: godot --headless --path . -s res://tools/mesh_bake/bake_static_meshes.gd -- <scene gốc .tscn> <scene gộp .scn>
##
## Con trực tiếp của gốc chỉ gồm Node3D/MeshInstance3D, không script, không ẩn → được gộp.
## Con nào có thứ khác (script, va chạm, đèn, cửa…) → giữ nguyên như trong scene gốc.
## Scene gốc là bản để sửa; sửa xong thì chạy lại lệnh trên (scripts/tests/castle_bake_check.gd báo nếu quên).
##
## Hình giữ nguyên từng đỉnh: vị trí lưu số thực (không nén lại), pháp tuyến biến đổi như shader của Godot.
## Mảnh gốc không có pháp tuyến (bộ tường thành): Godot chiếu sáng cả mảnh theo một hướng cố định, nên cả tháp
## sáng hết hoặc tối hết. Bản gộp ghi pháp tuyến phẳng của từng tam giác (flat_normal) để mặt hướng nắng sáng,
## mặt khuất tối; vì thế các mảnh đó trong bản gộp sáng tối khác bản gốc trong editor.
## Bản gộp không có LOD và bóng rút gọn của bản gốc.

## Chỉ gộp chung các mảnh có cùng những thuộc tính đỉnh này (pháp tuyến luôn được ghi nên không cần so).
const ATTRIBUTES := Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2
## Mảnh có những thuộc tính này (xương, dữ liệu riêng của shader) thì giữ nguyên, không gộp.
const UNSUPPORTED := Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 \
	| Mesh.ARRAY_FORMAT_CUSTOM3 | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[1].ends_with(".scn"):
		printerr("Cần 2 tham số: <scene gốc .tscn> <scene gộp .scn>")
		quit(2)
		return
	var src := (load(args[0]) as PackedScene).instantiate() as Node3D
	var out := bake(src)
	# Giữ UID cũ khi gộp lại, để scene đang trỏ tới bản gộp (wood.tscn) không gãy tham chiếu.
	var uid := _file_uid(args[1])
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()
	var packed := PackedScene.new()
	var err := packed.pack(out)
	if err == OK:
		err = ResourceSaver.save(packed, args[1])
	if err == OK:
		err = ResourceSaver.set_uid(args[1], uid)
	var surfaces := 0
	for c in out.get_children():
		if c is MeshInstance3D:
			surfaces += (c as MeshInstance3D).mesh.get_surface_count()
	print("Gộp %s → %s (%s): %d mảnh vẽ, giữ nguyên %s (%s)" % [args[0], args[1], ResourceUID.id_to_text(uid), surfaces,
		", ".join(out.get_children().filter(func(c): return not c is MeshInstance3D).map(func(c): return str(c.name))), error_string(err)])
	out.free()
	src.free()
	quit(0 if err == OK else 1)


## Trả về gốc mới cùng tên; src bị lấy mất các con được giữ nguyên.
static func bake(src: Node3D) -> Node3D:
	var out := Node3D.new()
	out.name = src.name
	out.transform = src.transform
	var groups := {}
	var keep: Array[Node] = []
	for child in src.get_children():
		if _is_static_visual(child):
			_collect(child, src, groups)
		else:
			keep.append(child)
	var i := 0
	for key in groups:
		var g: Dictionary = groups[key]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _merge(g.parts, g.format))
		mesh.surface_set_material(0, g.material)
		var mi := MeshInstance3D.new()
		mi.name = "Gop_%02d_%s" % [i, String(g.material.resource_name if g.material else "").validate_node_name()]
		mi.mesh = mesh
		mi.cast_shadow = g.cast_shadow
		mi.layers = g.layers
		out.add_child(mi)
		mi.owner = out
		i += 1
	for child in keep:
		var owned := _all(child).filter(func(n: Node) -> bool: return n.owner == src)
		for n in owned:
			n.owner = null
		src.remove_child(child)
		out.add_child(child)
		for n in owned:
			n.owner = out
	return out


static func _is_static_visual(root: Node) -> bool:
	for n in _all(root):
		if n.get_class() not in ["Node3D", "MeshInstance3D"] or n.get_script() != null:
			return false
		if not (n as Node3D).visible or (n as Node3D).top_level:
			return false
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if mi.skin != null or mi.visibility_range_end > 0.0 or mi.mesh == null:
			return false
		var xf := _xform(mi, root.get_parent())
		if xf.basis.determinant() <= 0.0:          # mảnh bị lật gương: thứ tự đỉnh đảo, không gộp
			return false
		for s in mi.mesh.get_surface_count():
			if _raw_format(mi.mesh, s) & UNSUPPORTED or mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				return false
	return true


static func _collect(root: Node, src: Node3D, groups: Dictionary) -> void:
	for n in _all(root):
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		var xf := _xform(mi, src)
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var raw := _raw_format(mi.mesh, s)
			var format := raw & ATTRIBUTES
			# Mảnh không có pháp tuyến sẽ được ghi pháp tuyến phẳng. Godot luôn gắn tangent cho lưới có pháp tuyến,
			# nên xếp mảnh đó chung nhóm với các mảnh có pháp tuyến cùng vật liệu (vd. tháp bộ kit với tường mới).
			if raw & Mesh.ARRAY_FORMAT_NORMAL == 0:
				format |= Mesh.ARRAY_FORMAT_TANGENT
			# Nhiều file mô hình chứa bản sao giống hệt của cùng một vật liệu: gộp theo nội dung, không theo đối tượng.
			var key := [material_key(mat), format, mi.cast_shadow, mi.layers]
			if not groups.has(key):
				# Bản sao để vật liệu nằm hẳn trong scene gộp; ảnh vẫn trỏ về file gốc.
				groups[key] = {"material": mat.duplicate() if mat else null, "format": format, "cast_shadow": mi.cast_shadow, "layers": mi.layers, "parts": []}
			groups[key].parts.append([mi.mesh, s, xf])


## Pháp tuyến phẳng của tam giác (a, b, c). Godot coi mặt trước là mặt có đỉnh theo chiều kim đồng hồ,
## nên lấy (c - a) × (b - a); scripts/tests/castle_bake_check.gd so dấu này với BoxMesh.
static func flat_normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a).normalized()


## Ghép các mảnh [mesh, surface, transform] thành mảng đỉnh của một surface, tọa độ theo gốc scene.
static func _merge(parts: Array, format: int) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in parts:
		var a: Array = (part[0] as Mesh).surface_get_arrays(part[1])
		var xf: Transform3D = part[2]
		var normal_basis := xf.basis.inverse().transposed()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var src_idx := PackedInt32Array(a[Mesh.ARRAY_INDEX]) if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pv.size()))
		# Có pháp tuyến: giữ nguyên các đỉnh dùng chung. Không có: mỗi tam giác 3 đỉnh riêng mang pháp tuyến phẳng.
		var order := PackedInt32Array(range(pv.size())) if a[Mesh.ARRAY_NORMAL] != null else src_idx
		var base := verts.size()
		for k in order:
			verts.append(xf * pv[k])
		if a[Mesh.ARRAY_NORMAL] != null:
			for nv in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
				normals.append((normal_basis * nv).normalized())
		else:
			for t in range(base, verts.size(), 3):
				var d := flat_normal(verts[t], verts[t + 1], verts[t + 2])
				normals.append_array([d, d, d])
		if format & Mesh.ARRAY_FORMAT_TANGENT and a[Mesh.ARRAY_TANGENT] != null:
			var pt: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for k in order:
				var tv := (xf.basis * Vector3(pt[k * 4], pt[k * 4 + 1], pt[k * 4 + 2])).normalized()
				tangents.append_array([tv.x, tv.y, tv.z, pt[k * 4 + 3]])
		elif format & Mesh.ARRAY_FORMAT_TANGENT:
			# Mảnh không có tangent (mảnh không pháp tuyến của bộ kit): tạo tangent vuông góc với pháp tuyến.
			for k in range(base, verts.size()):
				var nk := normals[k]
				var tv := nk.cross(Vector3.UP if absf(nk.y) < 0.99 else Vector3.RIGHT).normalized()
				tangents.append_array([tv.x, tv.y, tv.z, 1.0])
		if format & Mesh.ARRAY_FORMAT_COLOR:
			var pc: PackedColorArray = a[Mesh.ARRAY_COLOR]
			for k in order:
				colors.append(pc[k])
		if format & Mesh.ARRAY_FORMAT_TEX_UV:
			var pu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for k in order:
				uv.append(pu[k])
		if format & Mesh.ARRAY_FORMAT_TEX_UV2:
			var pu2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			for k in order:
				uv2.append(pu2[k])
		if a[Mesh.ARRAY_NORMAL] != null:
			for k in src_idx:
				indices.append(base + k)
		else:
			for k in order.size():
				indices.append(base + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if format & Mesh.ARRAY_FORMAT_TANGENT:
		arrays[Mesh.ARRAY_TANGENT] = tangents
	if format & Mesh.ARRAY_FORMAT_COLOR:
		arrays[Mesh.ARRAY_COLOR] = colors
	if format & Mesh.ARRAY_FORMAT_TEX_UV:
		arrays[Mesh.ARRAY_TEX_UV] = uv
	if format & Mesh.ARRAY_FORMAT_TEX_UV2:
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	return arrays


## UID ghi trong đầu file .scn (ResourceLoader.get_resource_uid không đọc được khi chạy bằng -s).
## Đầu file: "RSRC", 5 số u32 (thứ tự byte, real64, phiên bản ×3), tên kiểu, u64 vị trí metadata, u32 cờ, u64 UID.
static func _file_uid(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "RSRC" or f.get_32() != 0:
		return ResourceUID.INVALID_ID
	f.get_buffer(16)
	f.get_buffer(f.get_32())
	f.get_64()
	return f.get_64() if f.get_32() & 2 else ResourceUID.INVALID_ID


static func _xform(n: Node, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := n
	while cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _raw_format(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(surface)
	var arrays := mesh.surface_get_arrays(surface)
	var format := 0
	for a in Mesh.ARRAY_MAX:
		if arrays[a] != null:
			format |= 1 << a
	return format


## Hai vật liệu cùng khóa khi mọi thuộc tính được lưu đều bằng nhau (ảnh, shader so theo đường dẫn file).
static func material_key(m: Material) -> String:
	if m == null:
		return ""
	var parts := PackedStringArray([m.get_class()])
	for p in m.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE == 0 or p.name in ["resource_local_to_scene", "script"]:
			continue
		var v: Variant = m.get(p.name)
		if v is Resource:
			v = (v as Resource).resource_path if not (v as Resource).resource_path.is_empty() else str(v)
		parts.append("%s=%s" % [p.name, v])
	return "|".join(parts)


static func _all(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out
