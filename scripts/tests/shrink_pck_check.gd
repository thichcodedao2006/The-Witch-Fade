extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/shrink_pck_check.gd
# Kiểm tra công cụ nén lại gói web: nội dung không đổi, chỉ nhỏ đi.
const Shrinker := preload("res://tools/web_export/pck_shrinker.gd")
const DIR := "user://shrink_pck_check"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _write(path: String, data: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


func _texture_bytes(path: String) -> PackedByteArray:
	var t := CompressedTexture2D.new()
	t.load(path)
	return t.get_image().get_data()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	Shrinker.use_best_webp()
	# 1. Resource nhị phân chưa nén (mesh, scene…)
	var mesh := ArrayMesh.new()
	var box := SphereMesh.new()
	box.radial_segments = 128
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	ResourceSaver.save(mesh, DIR + "/a.res")
	var raw := FileAccess.get_file_as_bytes(DIR + "/a.res")
	var packed := Shrinker.shrink(raw)
	_check(packed.size() < raw.size() * 0.8, "mesh nhỏ đi (%d → %d)" % [raw.size(), packed.size()])
	_write(DIR + "/b.res", packed)
	var back := load(DIR + "/b.res") as ArrayMesh
	_check(back != null and back.surface_get_arrays(0)[0] == mesh.surface_get_arrays(0)[0]
		and back.surface_get_arrays(0)[Mesh.ARRAY_INDEX] == mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX], "mesh nạp lại y hệt")

	# Scene thật: nhiều tài nguyên con, tài nguyên ngoài, script
	var scene_path := "res://scenes/enemy/moc/boar.tscn"
	var scene := load(scene_path) as PackedScene
	ResourceSaver.save(scene, DIR + "/s.scn")
	var scn := FileAccess.get_file_as_bytes(DIR + "/s.scn")
	var scn_small := Shrinker.shrink(scn)
	_write(DIR + "/s2.scn", scn_small)
	var scene2 := load(DIR + "/s2.scn") as PackedScene
	_check(scn_small.size() < scn.size() and scene2 != null and scene2.get_state().get_node_count() == scene.get_state().get_node_count()
		and _props(scene2) == _props(load(DIR + "/s.scn")), "scene nhiều tài nguyên con nạp lại y hệt (%d → %d)" % [scn.size(), scn_small.size()])

	# 2. Ảnh nén không mất dữ liệu, có cả vùng trong suốt: từng điểm ảnh phải y hệt
	for src: String in ["res://assets/monsters/moc/wood_stag/vfx_mh/MH-BURST_p3.png", "res://assets/characters/new_witch/spritesheets_idx"]:
		var png := src if src.ends_with(".png") else src + "/" + _first_png(src)
		var ctex := _imported(png)
		var tex := FileAccess.get_file_as_bytes(ctex)
		var small := Shrinker.shrink(tex)
		_write(DIR + "/c.ctex", small)
		_check((small.size() < tex.size() or not src.ends_with(".png")) and _texture_bytes(DIR + "/c.ctex") == _texture_bytes(ctex),
			"%s: %d → %d, điểm ảnh y hệt" % [png.get_file(), tex.size(), small.size()])

	# 3. Thứ khác giữ nguyên từng byte
	var rocks := FileAccess.get_file_as_bytes(_imported("res://assets/nature_pack/" + _first_png("res://assets/nature_pack", "Rocks_Diffuse")))
	_check(Shrinker.shrink(rocks) == rocks, "ảnh nén VRAM giữ nguyên")
	_check(Shrinker.shrink("chữ".to_utf8_buffer()) == "chữ".to_utf8_buffer(), "file chữ giữ nguyên")
	_check(Shrinker.shrink(packed) == packed, "đã nén rồi thì giữ nguyên")

	# 4. Cả gói: Godot gắn được gói mới và đọc đúng từng file
	_write(DIR + "/t.txt", "xin chào".to_utf8_buffer())
	var p := PCKPacker.new()
	p.pck_start(DIR + "/in.pck")
	p.add_file("res://shrink_test/a.res", DIR + "/a.res")
	p.add_file("res://shrink_test/t.txt", DIR + "/t.txt")
	p.flush()
	_check(Shrinker.shrink_pack(DIR + "/in.pck", DIR + "/out.pck", "") == OK, "ghi được gói mới")
	_check(ProjectSettings.load_resource_pack(DIR + "/out.pck"), "Godot gắn được gói mới")
	var m := load("res://shrink_test/a.res") as ArrayMesh
	_check(m != null and m.surface_get_arrays(0)[0] == mesh.surface_get_arrays(0)[0]
		and FileAccess.get_file_as_string("res://shrink_test/t.txt") == "xin chào", "đọc đúng file trong gói mới")
	# 5. Lần sau lấy lại kết quả cũ, ra đúng gói như lần đầu
	_check(Shrinker.shrink_pack(DIR + "/in.pck", DIR + "/out2.pck", "") == OK
		and FileAccess.get_file_as_bytes(DIR + "/out2.pck") == FileAccess.get_file_as_bytes(DIR + "/out.pck"), "chạy lại ra đúng gói cũ")
	_check(Shrinker.shrink_pack(DIR + "/t.txt", DIR + "/x.pck", "") != OK, "không phải gói Godot thì báo lỗi")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)


func _props(scene: PackedScene) -> Array:
	var out := []
	var st := scene.get_state()
	for n in st.get_node_count():
		for p in st.get_node_property_count(n):
			var v: Variant = st.get_node_property_value(n, p)
			out.append([st.get_node_path(n), st.get_node_property_name(n, p), v.get_class() if v is Object else v])
	return out


func _first_png(dir: String, begins := "") -> String:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and f.begins_with(begins):
			return f
	return ""


func _imported(png: String) -> String:
	var cfg := ConfigFile.new()
	cfg.load(png + ".import")
	return cfg.get_value("deps", "dest_files")[0]
