@tool
extends EditorScript

## Chạy 1 lần: Script Editor → File → Run (Ctrl+Shift+X). COMMIT map_object_library.meshlib TRƯỚC.
## Cho nhà (Nha_*) trong map_object_library tự mờ khi che người chơi, không cần SeeThroughZone:
##   1. Surface còn StandardMaterial → đổi sang see_through_env (giữ texture, màu, UV, alpha).
##   2. Tách material riêng cho từng nhà (trước đây các nhà dùng chung MI_Plaster_SeeThrough…),
##      vì số đo vùng che (occluder_*) là của từng nhà.
##   3. Đo AABB nhà → ghi occluder_center / bottom / top / radius, bật auto_fade.
## Chạy lại an toàn: material đã tách cho nhà nào thì chỉ ghi lại số đo.
## Chạy lại tool này nếu dựng lại meshlib hoặc chạy lại convert_house_see_through.gd.

const LIB_PATH := "res://assets/meshes/map_object_library.meshlib"
const SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"
const ITEM_PREFIXES: Array[String] = ["Nha_"]

## Kính cửa sổ. true: đổi luôn, kính mờ cùng nhà nhưng thành kính đục (shader không có trong suốt).
## false: giữ kính trong suốt, nhưng khi nhà mờ thì ô kính "lơ lửng" giữa không trung.
const CONVERT_GLASS := true
const GLASS_NAMES: Array[String] = ["MI_WindowGlass"]

## Phần thấp hơn mức này (mét, tính từ đáy nhà) không tính là che: đi sát chân tường không làm nhà mờ.
const BOTTOM_OFFSET := 0.5
## Nới bán kính vùng che (mét, tỉ lệ 1 của mesh).
const RADIUS_MARGIN := 0.3
## Đánh dấu material đã tách cho nhà nào.
const META_OWNER := &"fade_owner"

var _shader: Shader


func _run() -> void:
	var lib := load(LIB_PATH) as MeshLibrary
	_shader = load(SHADER_PATH) as Shader
	if lib == null or _shader == null:
		push_error("Không load được %s hoặc %s" % [LIB_PATH, SHADER_PATH])
		return

	var changed := 0
	for id in lib.get_item_list():
		var item_name := lib.get_item_name(id)
		if not _matches(item_name):
			continue
		var src := lib.get_item_mesh(id)
		if src == null:
			push_warning("Item %s không có mesh" % item_name)
			continue

		var mesh := src.duplicate() as Mesh
		var params := _fit(mesh)
		var per_item := {}          # material gốc → bản riêng của nhà này (surface dùng chung thì dùng chung)
		var kept: Array[String] = []
		for s in mesh.get_surface_count():
			var orig := mesh.surface_get_material(s)
			var mat := _material_for(orig, item_name, per_item)
			if mat == null:
				kept.append(orig.resource_name if orig else "(trống)")
				continue
			for key in params:
				mat.set_shader_parameter(key, params[key])
			mesh.surface_set_material(s, mat)
		lib.set_item_mesh(id, mesh)
		changed += 1
		print("  id=%d %-22s %d material riêng | cao %.2f→%.2f  r=%.2f  tâm=%s%s" % [
			id, item_name, per_item.values().filter(func(m): return m != null).size(),
			params[&"occluder_bottom"], params[&"occluder_top"], params[&"occluder_radius"],
			params[&"occluder_center"],
			("  | giữ: " + ", ".join(kept)) if not kept.is_empty() else ""])

	if changed == 0:
		print("Không tìm thấy item nào khớp %s" % [ITEM_PREFIXES])
		return
	lib.take_over_path(LIB_PATH)
	var err := ResourceSaver.save(lib, LIB_PATH)
	if err != OK:
		push_error("Lưu %s thất bại: %d" % [LIB_PATH, err])
		return
	print("Đã xử lý %d nhà trong %s. Mở lại Wood.tscn để thấy thay đổi." % [changed, LIB_PATH])
	EditorInterface.get_resource_filesystem().scan()


func _matches(item_name: String) -> bool:
	for prefix in ITEM_PREFIXES:
		if item_name.begins_with(prefix):
			return true
	return false


## Hộp bao của cả nhà (mọi surface) ở tỉ lệ 1. Shader tự nhân theo scale / xoay của ô GridMap.
func _fit(mesh: Mesh) -> Dictionary:
	var box := mesh.get_aabb()
	var c := box.get_center()
	return {
		&"auto_fade": true,
		&"occluder_center": Vector2(c.x, c.z),
		&"occluder_bottom": box.position.y + BOTTOM_OFFSET,
		&"occluder_top": box.end.y,
		&"occluder_radius": maxf(box.size.x, box.size.z) * 0.5 + RADIUS_MARGIN,
	}


## Material see_through_env riêng của nhà item_name cho surface đang dùng src. null = giữ nguyên.
func _material_for(src: Material, item_name: String, per_item: Dictionary) -> ShaderMaterial:
	if src == null:
		return null
	if per_item.has(src):
		return per_item[src]

	var out: ShaderMaterial = null
	var sm := src as ShaderMaterial
	if sm and sm.shader == _shader:
		# Đã là see_through: của nhà này rồi thì dùng luôn, của chung / nhà khác thì tách bản sao
		out = sm if sm.get_meta(META_OWNER, "") == item_name else sm.duplicate() as ShaderMaterial
	elif src is BaseMaterial3D:
		out = _from_standard(src as BaseMaterial3D)

	if out and out.get_meta(META_OWNER, "") != item_name:
		out.set_meta(META_OWNER, item_name)
		var base := src.resource_name.get_slice("_SeeThrough", 0)
		out.resource_name = "%s_SeeThrough_%s" % [base, item_name]
	per_item[src] = out
	return out


## StandardMaterial → see_through_env, giữ thông số chính. null nếu không đổi được.
func _from_standard(base: BaseMaterial3D) -> ShaderMaterial:
	var reason := ""
	if GLASS_NAMES.has(base.resource_name) and not CONVERT_GLASS:
		reason = "kính (CONVERT_GLASS = false)"
	elif base.uv1_triplanar:
		reason = "triplanar (shader chỉ dùng UV, đổi sẽ lệch texture)"
	elif base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		reason = "billboard"
	if reason != "":
		print("      giữ %s: %s" % [base.resource_name, reason])
		return null

	var sm := ShaderMaterial.new()
	sm.shader = _shader
	sm.set_shader_parameter(&"albedo_texture", base.albedo_texture)
	sm.set_shader_parameter(&"albedo_color", base.albedo_color)
	sm.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
	sm.set_shader_parameter(&"uv1_scale", base.uv1_scale)
	sm.set_shader_parameter(&"uv1_offset", base.uv1_offset)
	sm.set_shader_parameter(&"alpha_scissor", _scissor_of(base))
	print("      %-20s → see_through_env (từ StandardMaterial)" % base.resource_name)
	return sm


## Giống convert_house_see_through.gd: Alpha Scissor giữ ngưỡng, các kiểu trong suốt khác cắt ở 0.5.
func _scissor_of(base: BaseMaterial3D) -> float:
	match base.transparency:
		BaseMaterial3D.TRANSPARENCY_DISABLED:
			return 0.0
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			return base.alpha_scissor_threshold
		_:
			return 0.5
