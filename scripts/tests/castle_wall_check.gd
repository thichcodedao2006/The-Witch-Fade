extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/castle_wall_check.gd
# Tường thành mới của lâu đài Mộc Thành (tools/castle_wall/make_castle_wall.gd) thay cho mảnh góc của bộ kit
# bị lật mặt. Mỗi đoạn tường phải: kín mọi phía và quay mặt ra ngoài (nhìn từ đâu cũng không xuyên),
# không có hai hộp chồng nhau (mặt trùng gây nhấp nháy), đúng màu bảng màu của bộ kit, ít tam giác,
# và dùng chung vật liệu với tháp để khi gộp tường và tháp chỉ tốn một lệnh vẽ.
# Scene lâu đài gốc phải bỏ hết mảnh hỏng, có tháp ở 4 góc, tường liền không khe dọc cả 4 cạnh,
# và mỗi đoạn tường mới nằm gọn trong hộp va chạm tường (không đi xuyên hình).
const TOOL := "res://tools/castle_wall/make_castle_wall.gd"
const BAKE := "res://tools/mesh_bake/bake_static_meshes.gd"
const KIT := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/01_CastleKit_DoiMau/"
const TOWER := KIT + "GLB/TWF_Castle_Tower_2.glb"
const PALETTE := KIT + "TWF_CastlePalette.png"
## Ba mẫu tường và chiều dài của chúng (m).
const WALLS := {"TWF_TuongMoi_Doc.res": 39.8, "TWF_TuongMoi_Bac.res": 49.8, "TWF_TuongMoi_Nam.res": 12.9}
## Ô màu trong bảng màu 64×64 và mã màu phải thấy ở đó: thân, gờ/trụ/lỗ châu mai, lối đi, chân tường.
const COLORS := {Vector2(0.375, 0.375): "5a5853", Vector2(0.125, 0.125): "8a857b", Vector2(0.875, 0.125): "9e978a", Vector2(0.125, 0.375): "45474b"}
const LENGTH := 39.8
const PREFAB := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/03_Prefab_Godot/LauDai/LauDai_02_ThanhLuyTron.tscn"
const GATE := KIT + "TWF_Castle_Gate_2_Open_Clean.tscn"
const OLD_PIECES := [KIT + "GLB/TWF_Castle_Corner_2.glb", KIT + "GLB/TWF_Castle_Wall_Double.glb"]
const CORNERS := [Vector2(27.5, -45), Vector2(-27.5, -45), Vector2(27.5, 45), Vector2(-27.5, 45)]
## Trục 4 cạnh tường trong tọa độ lâu đài: [điểm đầu, điểm cuối] trên mặt phẳng (x, z), từ tháp góc tới tháp góc.
const LINES := [[Vector2(-27.5, -45), Vector2(27.5, -45)], [Vector2(-27.5, 44.88), Vector2(27.5, 44.88)],
	[Vector2(27.5, -45), Vector2(27.5, 45)], [Vector2(-27.5, -45), Vector2(-27.5, 45)]]
const COLLIDERS := ["WallNorth", "WallEast", "WallWest", "WallFrontLeft", "WallFrontRight"]
## Lớp va chạm riêng cho lưới hình dựng tạm khi dò khe, để không trúng hộp va chạm của lâu đài.
const PROBE_LAYER := 1 << 19
## Cửa vòm của cổng (trên trục tường nam): không phải khe hở.
const ARCH_X := Vector2(-1.2, 1.7)
const ARCH_TOP := 4.3
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)


func _run() -> void:
	_check(ResourceLoader.exists(TOOL), "có công cụ dựng tường %s" % TOOL)
	if not ResourceLoader.exists(TOOL):
		_finish()
		return
	var tool: GDScript = load(TOOL)
	var bake: GDScript = load(BAKE)
	_check_mesh(tool, bake, tool.call("build", LENGTH) as ArrayMesh, tool.call("boxes", LENGTH) as Array)
	for file in WALLS:
		var path: String = KIT + "TuongMoi/" + file
		var mesh := load(path) as ArrayMesh if ResourceLoader.exists(path) else null
		var ok := mesh != null and absf(mesh.get_aabb().size.z - WALLS[file]) <= 0.01
		_check(ok, "có mẫu tường %s dài %.1f m%s" % [file, WALLS[file], "" if mesh == null else " (đo được %.2f m)" % mesh.get_aabb().size.z])
	await _check_layout()
	_finish()


func _check_layout() -> void:
	var castle := (load(PREFAB) as PackedScene).instantiate() as Node3D
	root.add_child(castle)
	var old := castle.get_children().filter(func(c: Node) -> bool: return c.scene_file_path in OLD_PIECES)
	_check(old.is_empty(), "lâu đài không còn mảnh góc và đoạn tường cũ của bộ kit (còn %d)" % old.size())

	var towers: Array[Vector2] = []
	var walls: Array[AABB] = []
	var solids: Array[MeshInstance3D] = []
	for c in castle.get_children():
		if c.scene_file_path == TOWER:
			towers.append(Vector2((c as Node3D).position.x, (c as Node3D).position.z))
		if c.scene_file_path == TOWER or c.scene_file_path == GATE:
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				solids.append(mi)
		elif c is MeshInstance3D and str(c.name).begins_with("TuongMoi_"):
			walls.append(_rel_xform(c, castle) * (c as MeshInstance3D).mesh.get_aabb())
			solids.append(c)
	var missing := CORNERS.filter(func(p: Vector2) -> bool: return not towers.any(func(t: Vector2) -> bool: return t.distance_to(p) <= 0.05))
	_check(missing.is_empty(), "có tháp tròn ở cả 4 góc thành%s" % ("" if missing.is_empty() else ", thiếu " + str(missing)))
	_check(walls.size() == 7, "có 7 đoạn tường mới TuongMoi_* (%d)" % walls.size())

	# Dò khe bằng hình thật: dựng va chạm từ tam giác của tường, tháp và cổng, rồi bắn tia ngang xuyên qua tường
	# mỗi 5 cm dọc trục, ở 20 độ cao từ 0,25 tới 6,95 m. Tia nào không trúng gì là nhìn xuyên được (trừ cửa vòm).
	for mi in solids:
		var body := StaticBody3D.new()
		body.collision_layer = PROBE_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = mi.mesh.create_trimesh_shape()
		body.add_child(shape)
		mi.add_child(body)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = PROBE_LAYER
	ray.hit_back_faces = true
	var gaps: Array[String] = []
	for line in LINES:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var side := (b - a).normalized().orthogonal()
		var steps := int(a.distance_to(b) / 0.05)
		for i in steps + 1:
			var p: Vector2 = a.lerp(b, float(i) / steps)
			for k in 20:
				var h := 0.25 + 6.7 * k / 19.0
				if absf(a.y - b.y) < 0.01 and a.y > 0.0 and p.x > ARCH_X.x and p.x < ARCH_X.y and h < ARCH_TOP:
					continue
				ray.from = Vector3(p.x - side.x * 5.0, h, p.y - side.y * 5.0)
				ray.to = Vector3(p.x + side.x * 5.0, h, p.y + side.y * 5.0)
				if space.intersect_ray(ray).is_empty():
					gaps.append("(%.2f; %.2f; cao %.2f)" % [p.x, p.y, h])
	_check(gaps.is_empty(), "tường liền dọc 4 cạnh, không chỗ nhìn xuyên%s" % ("" if gaps.is_empty() else ": %d điểm hở, ví dụ %s" % [gaps.size(), ", ".join(gaps.slice(0, 6))]))

	var boxes: Array[AABB] = []
	for n in COLLIDERS:
		var cs := castle.get_node_or_null("CastleCollisions/" + n) as CollisionShape3D
		if cs != null and cs.shape is BoxShape3D:
			var size := (cs.shape as BoxShape3D).size
			boxes.append(AABB(cs.position - size / 2.0, size))
	var outside: Array[String] = []
	for w in walls:
		var inside := boxes.any(func(bx: AABB) -> bool: return w.position.x >= bx.position.x - 0.05 and w.end.x <= bx.end.x + 0.05 \
			and w.position.z >= bx.position.z - 0.05 and w.end.z <= bx.end.z + 0.05 and w.end.y <= bx.end.y + 0.05)
		if not inside:
			outside.append(str(w))
	_check(boxes.size() == COLLIDERS.size() and not walls.is_empty() and outside.is_empty(),
		"mỗi đoạn tường mới nằm gọn trong một hộp va chạm tường%s" % ("" if outside.is_empty() else ": lòi ra " + ", ".join(outside)))
	castle.free()


## Biến đổi của node n tính theo gốc lâu đài (scene chưa vào cây nên không dùng global_transform được).
static func _rel_xform(n: Node, root: Node) -> Transform3D:
	var xf := (n as Node3D).transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _check_mesh(tool: GDScript, bake: GDScript, mesh: ArrayMesh, boxes: Array) -> void:
	var box := mesh.get_aabb()
	_check(absf(box.position.y + 0.15) <= 0.01 and absf(box.end.y - 8.2) <= 0.01, "tường cao từ -0,15 tới 8,2 m (%.2f..%.2f)" % [box.position.y, box.end.y])
	_check(box.position.x >= -1.6 - 1e-4 and box.end.x <= 1.6 + 1e-4, "tường dày tối đa 3,2 m (%.2f..%.2f)" % [box.position.x, box.end.x])
	_check(absf(box.position.z + LENGTH / 2.0) <= 0.01 and absf(box.end.z - LENGTH / 2.0) <= 0.01, "tường dài %.1f m, tâm ở gốc" % LENGTH)

	# Hai hộp chồng thể tích lên nhau thì có mặt trùng nhau cùng chiều → nhấp nháy.
	var overlaps := 0
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var a: AABB = boxes[i][0]
			var b: AABB = boxes[j][0]
			var inter := a.intersection(b)
			if inter.size.x * inter.size.y * inter.size.z > 1e-6:
				overlaps += 1
	_check(boxes.size() > 0 and overlaps == 0, "%d hộp, không cặp nào chồng nhau (%d cặp chồng)" % [boxes.size(), overlaps])

	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nv: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tris := idx.size() / 3

	var bad_normals := 0
	for i in range(0, idx.size(), 3):
		var n: Vector3 = bake.call("flat_normal", v[idx[i]], v[idx[i + 1]], v[idx[i + 2]])
		for k in 3:
			if nv.is_empty() or n.dot(nv[idx[i + k]]) < 0.999:
				bad_normals += 1
				break
	_check(bad_normals == 0, "hướng mặt lưu sẵn trùng chiều đỉnh ở mọi tam giác (%d tam giác lệch)" % bad_normals)

	var shells := _shells(v, idx)
	var open := 0
	var inward := 0
	for shell in shells:
		open += shell[0]
		if shell[1] >= 0.0:
			inward += 1
	_check(open == 0 and inward == 0, "%d khối kín, quay mặt ra ngoài (%d cạnh hở, %d khối lật vào trong)" % [shells.size(), open, inward])

	_check(tris > 0 and tris <= 20 * LENGTH, "%d tam giác cho %.1f m (tối đa %d)" % [tris, LENGTH, int(20 * LENGTH)])

	var palette := Image.load_from_file(PALETTE)
	var bad_uv := 0
	for u in uv:
		var found := false
		for c in COLORS:
			if u.is_equal_approx(c):
				found = palette.get_pixel(int(c.x * palette.get_width()), int(c.y * palette.get_height())).to_html(false) == COLORS[c]
		if not found:
			bad_uv += 1
	_check(not uv.is_empty() and bad_uv == 0, "mọi đỉnh lấy màu từ 4 ô của bảng màu bộ kit (%d đỉnh sai)" % bad_uv)

	var tower := (load(TOWER) as PackedScene).instantiate()
	var tower_mat := (tower.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0)
	tower.free()
	_check(bake.call("material_key", mesh.surface_get_material(0)) == bake.call("material_key", tower_mat), "tường dùng cùng vật liệu với tháp Tower_2")


## Tách lưới thành các khối nối nhau qua vị trí đỉnh. Mỗi khối: [số cạnh hở, thể tích có dấu Σ a·(b×c)/6].
## Theo quy ước mặt trước của Godot, khối quay mặt ra ngoài có thể tích âm.
static func _shells(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var parent := {}
	var keys := PackedStringArray()
	for p in v:
		keys.append("%d,%d,%d" % [roundi(p.x * 1000), roundi(p.y * 1000), roundi(p.z * 1000)])
	for k in keys:
		parent[k] = k
	var root := func(x: String) -> String:
		while parent[x] != x:
			x = parent[x]
		return x
	for i in range(0, idx.size(), 3):
		var a: String = root.call(keys[idx[i]])
		for j in [1, 2]:
			var b: String = root.call(keys[idx[i + j]])
			if a != b:
				parent[b] = a
	var groups := {}
	for i in range(0, idx.size(), 3):
		var r: String = root.call(keys[idx[i]])
		if not groups.has(r):
			groups[r] = [{}, 0.0]
		var g: Array = groups[r]
		g[1] += v[idx[i]].dot(v[idx[i + 1]].cross(v[idx[i + 2]])) / 6.0
		for e in [[0, 1], [1, 2], [2, 0]]:
			var k1 := keys[idx[i + e[0]]]
			var k2 := keys[idx[i + e[1]]]
			var key := k1 + "|" + k2 if k1 < k2 else k2 + "|" + k1
			g[0][key] = int(g[0].get(key, 0)) + 1
	var out := []
	for r in groups:
		var open := 0
		for key in groups[r][0]:
			if int(groups[r][0][key]) % 2 != 0:
				open += 1
		out.append([open, groups[r][1]])
	return out
