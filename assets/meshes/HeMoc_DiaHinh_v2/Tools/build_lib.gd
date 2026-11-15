extends SceneTree
## Dựng MeshLibrary địa hình Hệ Mộc v2 (ô 2×2×2 m, sàn ở y=+1, khối vách y −1..+1)
const B := "res://assets/meshes/HeMoc_DiaHinh_v2/"
const ARC := 12   # số đoạn chia cung tròn
var mats := {}
var lib := MeshLibrary.new()
var items := []   # [name, mesh]

func mat(tex: String) -> StandardMaterial3D:
	if mats.has(tex): return mats[tex]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(B + "Textures/" + tex)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0; m.metallic_specular = 0.1
	m.resource_name = tex.get_file().get_basename()
	mats[tex] = m
	return m

func rot(p: Vector2, k: int) -> Vector2:
	for i in k: p = Vector2(-p.y, p.x)
	return p

## mặt trên (đa giác lồi/sao từ điểm đầu) – UV theo vị trí để texture không xoay
func add_top(st: SurfaceTool, poly: PackedVector2Array, k: int) -> void:
	var pts := []
	for p in poly: pts.append(rot(p, k))
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(Vector3.UP); st.set_uv(Vector2((p.x + 1.0) / 2.0, (p.y + 1.0) / 2.0)); st.add_vertex(Vector3(p.x, 1.0, p.y))

## mặt vách dọc theo đường gấp khúc, pháp tuyến cho trước tại từng điểm
func add_wall(st: SurfaceTool, path: Array, normals: Array, k: int) -> void:
	var u := 0.0
	for i in path.size() - 1:
		var a: Vector2 = rot(path[i], k); var b: Vector2 = rot(path[i + 1], k)
		var na: Vector2 = rot(normals[i], k); var nb: Vector2 = rot(normals[i + 1], k)
		var u2 := u + a.distance_to(b) / 2.0
		var q := [[a, u, 0.0, na], [b, u2, 0.0, nb], [b, u2, 1.0, nb], [a, u, 0.0, na], [b, u2, 1.0, nb], [a, u, 1.0, na]]
		for v in q:
			st.set_normal(Vector3(v[3].x, 0, v[3].y)); st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(Vector3(v[0].x, 1.0 - 2.0 * v[2], v[0].y))
		u = u2

func arc(c: Vector2, r: float, a0: float, a1: float) -> Array:
	var out := []
	for i in ARC + 1:
		var a := lerpf(deg_to_rad(a0), deg_to_rad(a1), float(i) / ARC)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

func mesh_from(parts: Array) -> ArrayMesh:
	## parts: [[texture, callable(st)]]
	var m := ArrayMesh.new()
	for pr in parts:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		pr[1].call(st)
		st.set_material(mat(pr[0]))
		st.commit(m)
	return m

func add_item(name: String, m: ArrayMesh) -> void:
	items.append([name, m])

const DN := {Vector2(0, 1): "S", Vector2(1, 0): "E", Vector2(0, -1): "N", Vector2(-1, 0): "W"}
func dname(v: Vector2) -> String: return DN[Vector2(roundf(v.x), roundf(v.y))]

func build() -> void:
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(B + "tex_index.json"))
	var full := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	# ---- 1. Sàn phẳng + chuyển tiếp bo cong (mỗi texture 1 khối)
	var names := idx.keys(); names.sort()
	for n in names:
		if n.begins_with("Vach"): continue
		var t: String = idx[n]
		add_item("San_" + n, mesh_from([[t, func(st): add_top(st, full, 0)]]))
	# ---- 2. Khối vách nổi (cao 2 m) – thẳng, góc lồi bo tròn, góc lõm bo tròn
	for tier in [["Tren", "Vach/Vach_TrenCo.png", "Co_01"], ["Duoi", "Vach/Vach_Duoi.png", "Co_01"], ["Cat", "Vach/Vach_DaCat.png", "Cat_01"]]:
		var side: String = tier[1]; var top: String = idx[tier[2]]
		for k in 4:
			var face := dname(rot(Vector2(0, 1), k))
			add_item("Vach%s_Canh_%s" % [tier[0], face], mesh_from([
				[top, func(st): add_top(st, full, k)],
				[side, func(st): add_wall(st, [Vector2(-1, 1), Vector2(1, 1)], [Vector2(0, 1), Vector2(0, 1)], k)]]))
			# góc lồi: vách hướng S + E, bo cung bán kính 1 m
			var c1 := dname(rot(Vector2(0, 1), k)); var c2 := dname(rot(Vector2(1, 0), k))
			var cn := ("S" if "S" in [c1, c2] else "N") + ("E" if "E" in [c1, c2] else "W")
			var a := arc(Vector2.ZERO, 1.0, 0.0, 90.0)
			var poly := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1)]); for p in a: poly.append(p)
			poly.append(Vector2(-1, 1))
			var path := [Vector2(1, -1)] + a + [Vector2(-1, 1)]
			var nrm := [Vector2(1, 0)]; for p in a: nrm.append(p.normalized())
			nrm.append(Vector2(0, 1))
			add_item("Vach%s_GocLoi_%s" % [tier[0], cn], mesh_from([
				[top, func(st): add_top(st, poly, k)],
				[side, func(st): add_wall(st, path, nrm, k)]]))
			# góc lõm (đặt ở ô thấp, chéo với khối nổi): phần đệm cong ở góc N-W của ô
			var d1 := dname(rot(Vector2(0, -1), k)); var d2 := dname(rot(Vector2(-1, 0), k))
			var cin := ("N" if "N" in [d1, d2] else "S") + ("W" if "W" in [d1, d2] else "E")
			var b := arc(Vector2.ZERO, 1.0, 270.0, 180.0)
			var ipoly := PackedVector2Array([Vector2(-1, -1)]); for p in b: ipoly.append(p)
			var inrm := []; for p in b: inrm.append(-p.normalized())
			add_item("Vach%s_GocLom_%s" % [tier[0], cin], mesh_from([
				[top, func(st): add_top(st, ipoly, k)],
				[side, func(st): add_wall(st, b, inrm, k)]]))

## ảnh xem trước cho bảng chọn GridMap (render thật bằng camera chéo)
func make_previews() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(128, 128); vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true
	root.add_child(vp)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 3.6
	vp.add_child(cam); cam.look_at_from_position(Vector3(3.2, 4.0, 3.2), Vector3(0, 0.2, 0))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); vp.add_child(sun); sun.light_energy = 1.1
	var env := WorldEnvironment.new(); var e := Environment.new(); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.72); e.ambient_light_energy = 0.6; env.environment = e; vp.add_child(env)
	var mi := MeshInstance3D.new(); vp.add_child(mi)
	for i in items.size():
		mi.mesh = items[i][1]
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		lib.set_item_preview(i, ImageTexture.create_from_image(img))

func _init() -> void:
	build()
	for i in items.size():
		lib.create_item(i); lib.set_item_name(i, items[i][0]); lib.set_item_mesh(i, items[i][1])
		lib.set_item_shapes(i, [items[i][1].create_trimesh_shape(), Transform3D()])
	if OS.get_cmdline_user_args().has("--previews"):
		await process_frame
		await make_previews()
	print("items ", items.size(), " save ", ResourceSaver.save(lib, B + "HeMoc_DiaHinh_v2.meshlib"))
	quit()
