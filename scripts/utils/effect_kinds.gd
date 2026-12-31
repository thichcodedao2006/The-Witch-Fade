## Gói điện thoại: dựng sẵn shader của các hiệu ứng hay gặp trong khu, lúc màn hình nạp đang che.
## Vì sao: mỗi kiểu vật liệu mới bắt Godot dựng 5–6 shader một lúc. Trên Samsung A51 là khựng 0,2–0,6 giây, đúng lúc quái vừa tung
## chiêu. Godot lại xóa shader khi không còn vật nào dùng, nên mỗi kiểu phải có một vật ẩn giữ nó tới hết phiên chơi.
##
## Danh sách hiệu ứng của từng khu nằm chung gói với nguồn shader (tools/web_export/shaders.json.gz) và cũng tự ghi khi chạy thử
## tại máy bằng serve.py: chơi (đánh nhau, tung chiêu) tới đâu, khu đó có thêm kiểu tới đó. Khu chưa ghi thì chạy như bình thường.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name EffectKinds
extends RefCounted

## Số kiểu dựng trong một khung hình, để thanh nạp còn nhích.
const PER_FRAME := 3
const SEND_AFTER := 1.0
## Đổi mỗi vật một khác mà không làm đổi shader.
const SAME_SHADER: Array[StringName] = [&"render_priority", &"particles_anim_h_frames", &"particles_anim_v_frames",
	&"particles_anim_loop", &"resource_local_to_scene"]

## Thuộc tính quyết định shader của Sprite3D / AnimatedSprite3D (ảnh không ảnh hưởng).
const SPRITE_PROPS := ["billboard", "transparent", "shaded", "double_sided", "no_depth_test",
	"fixed_size", "alpha_cut", "alpha_antialiasing_mode", "texture_filter", "render_priority"]

## Khu → các kiểu đã ghi (chuỗi JSON). Khu chưa có ở đây thì hỏi trang.
static var known := {}
## Gửi kiểu mới cho máy chủ chạy thử. Thay được khi kiểm thử.
static var send: Callable = _send_to_page
static var _held := {}
static var _scenes := {}
static var _zone := ""
static var _fresh: Array[String] = []
static var _tree: SceneTree


## Các kiểu vật liệu mà một vật dùng tới.
static func describe(node: Node) -> Array[String]:
	var out: Array[String] = []
	var g := node as GeometryInstance3D
	if g == null:
		return out
	var many := 1 if g is CPUParticles3D or g is GPUParticles3D or g is MultiMeshInstance3D else 0
	var found: Array[Material] = [g.material_override, g.material_overlay]
	if g is SpriteBase3D and g.material_override == null:
		var p := {}
		for prop in SPRITE_PROPS:
			if prop != "render_priority":
				p[prop] = int(g.get(prop))
		out.append(JSON.stringify({"p": p, "c": int(g.cast_shadow)}, "", true))
	elif g.material_override == null:
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for i in (g as MeshInstance3D).mesh.get_surface_count():
				found.append((g as MeshInstance3D).get_active_material(i))
		elif g is CPUParticles3D:
			found.append_array(_mesh_materials((g as CPUParticles3D).mesh))
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			found.append_array(_mesh_materials((g as MultiMeshInstance3D).multimesh.mesh))
		elif g is GPUParticles3D:
			for i in (g as GPUParticles3D).draw_passes:
				found.append_array(_mesh_materials((g as GPUParticles3D).get_draw_pass_mesh(i)))
	for m in found:
		var kind := {}
		if m is ShaderMaterial:
			var shader := (m as ShaderMaterial).shader
			if shader == null or not shader.resource_path.begins_with("res://"):
				continue
			kind = {"s": shader.resource_path}
		elif m is BaseMaterial3D:
			kind = {"m": _settings(m as BaseMaterial3D)}
		else:
			continue
		kind["i"] = many
		kind["c"] = int(g.cast_shadow)
		var text := JSON.stringify(kind, "", true)
		if not out.has(text):
			out.append(text)
	return out


static func _mesh_materials(mesh: Mesh) -> Array[Material]:
	var out: Array[Material] = []
	if mesh:
		for i in mesh.get_surface_count():
			out.append(mesh.surface_get_material(i))
	return out


## Các công tắc (bật/tắt, lựa chọn) khác mặc định: chúng quyết định shader. Màu, ảnh, con số thì không.
static func _settings(m: BaseMaterial3D) -> Dictionary:
	var out := {}
	for p in m.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE) or not (p.type in [TYPE_BOOL, TYPE_INT]) or SAME_SHADER.has(StringName(p.name)):
			continue
		var v: Variant = m.get(p.name)
		if v != ClassDB.class_get_property_default_value(&"StandardMaterial3D", p.name):
			out[p.name] = int(v)
	return out


## Một vật nhỏ dùng đúng kiểu ấy. null: ghi hỏng, hoặc shader không còn trong game.
static func make(kind: String) -> GeometryInstance3D:
	var json := JSON.new()
	if json.parse(kind) != OK or not (json.data is Dictionary):
		return null
	var d: Dictionary = json.data
	var out: GeometryInstance3D
	if d.has("p"):
		var s := Sprite3D.new()
		for prop in d["p"]:
			s.set(prop, d["p"][prop])
		s.texture = PlaceholderTexture2D.new()
		s.pixel_size = 0.02
		out = s
	else:
		var mat: Material
		if d.has("s"):
			var shader := _shader(d["s"])
			if shader == null:
				return null
			mat = ShaderMaterial.new()
			(mat as ShaderMaterial).shader = shader
		else:
			mat = StandardMaterial3D.new()
			for prop in d.get("m", {}):
				mat.set(prop, d["m"][prop])
		var quad := QuadMesh.new()
		quad.size = Vector2(0.02, 0.02)
		if d.get("i", 0):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = quad
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)      # mặc định cỡ 0: không được vẽ thì shader không được dựng
			mm.set_instance_color(0, Color.WHITE)
			out = MultiMeshInstance3D.new()
			(out as MultiMeshInstance3D).multimesh = mm
		else:
			out = MeshInstance3D.new()
			(out as MeshInstance3D).mesh = quad
		MobileMaterials.leave_alone(mat)     # ghi lại sau khi đã làm gọn rồi: giữ y nguyên
		out.material_override = mat
	out.cast_shadow = int(d.get("c", 0)) as GeometryInstance3D.ShadowCastingSetting
	return out


## path: file .gdshader, hoặc "file cảnh::tên" khi shader viết ngay trong file cảnh (nạp cảnh đó thì mới lấy được).
static func _shader(path: String) -> Shader:
	var file := path.get_slice("::", 0)
	if not ResourceLoader.exists(file):
		return null
	var res := load(file)
	if file == path:
		return res as Shader
	_scenes[file] = res
	return load(path) as Shader if ResourceLoader.has_cached(path) else null


## Dựng các kiểu của khu chưa có sẵn, để ngay trước camera. Trả về các vật đang hiện: vẽ xong thì gọi hide_all().
static func hold(area: Node, cam: Camera3D) -> Array[Node3D]:
	var shown: Array[Node3D] = []
	var viewport := area.get_viewport()
	for kind: String in kinds_of(WebShaderWait.zone_of(area.scene_file_path)):
		if _held.has(kind) and (_held[kind] == null or is_instance_valid(_held[kind])):
			continue
		var n := make(kind)
		_held[kind] = n
		if n == null:
			continue
		n.name = "GiuShader"
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		viewport.add_child(n, true)
		n.global_position = in_front(cam, shown.size())
		shown.append(n)
		if shown.size() % PER_FRAME == 0:
			await RenderingServer.frame_post_draw
			if not is_instance_valid(cam) or not cam.is_inside_tree():
				break
	return shown


## Xếp thành lưới nhỏ trước mặt camera, vật nào cũng lọt khung hình.
static func in_front(cam: Camera3D, i: int) -> Vector3:
	return cam.global_position - cam.global_basis.z * 2.0 + cam.global_basis.x * (i % 8 - 3.5) * 0.1 \
		+ cam.global_basis.y * ((i / 8) % 8 - 3.5) * 0.1


static func held_nodes() -> Array:
	return _held.values().filter(func(n: Variant) -> bool: return is_instance_valid(n))


static func kinds_of(zone: String) -> Array:
	if not known.has(zone):
		var text: Variant = JavaScriptBridge.eval("(window.ShaderWarm && window.ShaderWarm.kinds) ? window.ShaderWarm.kinds(%s) : '[]'"
			% JSON.stringify(zone), true) if OS.has_feature("web") else null
		var list: Variant = JSON.parse_string(text) if text is String else null
		known[zone] = list if list is Array else []
	return known[zone]


## Chạy thử tại máy: từ giờ ghi kiểu của mọi hiệu ứng hiện ra trong khu này.
static func watch(tree: SceneTree, zone: String) -> void:
	_zone = zone
	_tree = tree
	if not tree.node_added.is_connected(_seen):
		tree.node_added.connect(_seen)


## Thôi ghi. Gọi trước khi map mới vào cảnh, không thì mọi đồ vật của map ấy cũng bị coi là hiệu ứng.
static func stop() -> void:
	flush()
	_zone = ""
	if _tree and _tree.node_added.is_connected(_seen):
		_tree.node_added.disconnect(_seen)


## Trang có đang chạy thử tại máy không.
static func learning() -> bool:
	if not OS.has_feature("web"):
		return false
	# Trả về chuỗi: true / false của trang sang tới đây là số, so với true thì Godot báo lỗi.
	return str(JavaScriptBridge.eval(
		"(window.ShaderWarm && window.ShaderWarm.learning && window.ShaderWarm.learning()) ? 'co' : 'khong'", true)) == "co"


static func _seen(node: Node) -> void:
	if node is GeometryInstance3D:
		_note.call_deferred(node)            # cuối khung: hiệu ứng thường đặt nốt vật liệu ngay sau khi vào cảnh


static func _note(node: Variant) -> void:
	if _zone == "" or not is_instance_valid(node) or String((node as Node).name).begins_with("GiuShader"):
		return
	for kind in describe(node as Node):
		if kinds_of(_zone).has(kind):
			continue
		known[_zone].append(kind)
		_fresh.append(kind)
		if _fresh.size() == 1:
			_tree.create_timer(SEND_AFTER).timeout.connect(flush)


static func flush() -> void:
	if not _fresh.is_empty():
		send.call(_zone, _fresh.duplicate())
		_fresh.clear()


static func _send_to_page(zone: String, list: Array) -> void:
	JavaScriptBridge.eval("window.ShaderWarm.sendKinds(%s, %s)" % [JSON.stringify(zone), JSON.stringify(JSON.stringify(list))], true)
