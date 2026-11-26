@tool
extends EditorScript

## Chạy MỘT LẦN: đổi vật liệu của các nhà (Nha_01..05) trong map_object_library.meshlib
## sang ShaderMaterial see_through_env, để nhà mờ được khi người chơi vào SeeThroughZone.
## Giữ texture màu, màu, UV, normal map và độ nhám của vật liệu gốc.
## Chạy lại vẫn an toàn: surface nào đã dùng shader này thì bỏ qua.
##
## Cách chạy: mở file trong Script Editor → File → Run (Ctrl + Shift + X).

const LIB_PATH := "res://assets/meshes/map_object_library.meshlib"
const SHADER_PATH := "res://assets/shaders/world/see_through_env.gdshader"
## Item có tên bắt đầu bằng một trong các tiền tố này sẽ được đổi.
const ITEM_PREFIXES: Array[String] = ["Nha_"]
## Vật liệu giữ nguyên (theo resource_name), ví dụ kính cửa sổ.
const KEEP_MATERIALS: Array[String] = ["MI_WindowGlass"]

var _shader: Shader
## Vật liệu gốc -> ShaderMaterial đã đổi (null = giữ nguyên). Vật liệu dùng chung chỉ đổi 1 lần.
var _cache: Dictionary = {}


func _run() -> void:
	var lib := load(LIB_PATH) as MeshLibrary
	if lib == null:
		push_error("Không load được %s" % LIB_PATH)
		return
	_shader = load(SHADER_PATH) as Shader
	if _shader == null:
		push_error("Không load được %s" % SHADER_PATH)
		return
	if not _shader_has_param(&"use_normal_map"):
		push_warning("Shader chưa có use_normal_map / normal_texture / roughness → nhà sẽ mất normal map.")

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
		var converted := 0
		for surface in mesh.get_surface_count():
			var sm := _convert(mesh.surface_get_material(surface))
			if sm:
				mesh.surface_set_material(surface, sm)
				converted += 1
		if converted > 0:
			lib.set_item_mesh(id, mesh)
			changed += 1
		print("  id=%d  %-24s đổi %d/%d surface" % [id, item_name, converted, mesh.get_surface_count()])

	if changed == 0:
		print("Không có item nào cần đổi.")
		return

	lib.take_over_path(LIB_PATH)
	var err := ResourceSaver.save(lib, LIB_PATH)
	if err != OK:
		push_error("Lưu %s thất bại: %d" % [LIB_PATH, err])
		return
	print("Đã đổi %d item trong %s" % [changed, LIB_PATH])
	EditorInterface.get_resource_filesystem().scan()


func _matches(item_name: String) -> bool:
	for prefix in ITEM_PREFIXES:
		if item_name.begins_with(prefix):
			return true
	return false


func _shader_has_param(param: StringName) -> bool:
	for u in _shader.get_shader_uniform_list():
		if StringName(u.name) == param:
			return true
	return false


## ShaderMaterial giữ thông số của vật liệu gốc. null = không đổi surface này.
func _convert(src: Material) -> ShaderMaterial:
	var as_shader := src as ShaderMaterial
	if as_shader and as_shader.shader == _shader:
		return null                                   # đã đổi ở lần chạy trước
	if _cache.has(src):
		return _cache[src]

	var base := src as BaseMaterial3D
	var reason := ""
	if base == null:
		reason = "không phải StandardMaterial (%s)" % (src.get_class() if src else "trống")
	elif KEEP_MATERIALS.has(base.resource_name):
		reason = "nằm trong KEEP_MATERIALS"
	elif base.uv1_triplanar:
		reason = "triplanar"
	elif base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		reason = "billboard"
	if reason != "":
		print("      giữ %s: %s" % [src.resource_name if src else "?", reason])
		_cache[src] = null
		return null

	var sm := ShaderMaterial.new()
	sm.shader = _shader
	sm.resource_name = base.resource_name + "_SeeThrough"
	sm.set_shader_parameter(&"albedo_texture", base.albedo_texture)
	sm.set_shader_parameter(&"albedo_color", base.albedo_color)
	sm.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
	sm.set_shader_parameter(&"uv1_scale", base.uv1_scale)
	sm.set_shader_parameter(&"uv1_offset", base.uv1_offset)
	sm.set_shader_parameter(&"alpha_scissor", _scissor_of(base))

	var has_normal := base.normal_enabled and base.normal_texture != null
	sm.set_shader_parameter(&"use_normal_map", has_normal)
	if has_normal:
		sm.set_shader_parameter(&"normal_texture", base.normal_texture)
	sm.set_shader_parameter(&"roughness", base.roughness)

	_cache[src] = sm
	print("      %-20s → see_through_env%s" % [base.resource_name, " (+normal)" if has_normal else ""])
	return sm


## Giống build_map_object_library.gd: Alpha Scissor giữ ngưỡng, các kiểu trong suốt khác cắt ở 0.5.
func _scissor_of(base: BaseMaterial3D) -> float:
	match base.transparency:
		BaseMaterial3D.TRANSPARENCY_DISABLED:
			return 0.0
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			return base.alpha_scissor_threshold
		_:
			return 0.5
