## Gói điện thoại: ánh sáng của các đèn đứng yên được tính sẵn vào từng đỉnh, thay vì tính lại cả 8 đèn cho mỗi điểm ảnh.
## Bản máy tính không dùng. Dữ liệu do tools/mesh_bake/bake_hive_light.gd ghi, đừng sửa tay.
## Nhân vật và quái vẫn được đèn thật chiếu; nắng và bóng đổ trên sàn, tường vẫn tính thật.
class_name BakedLight
extends Resource

## Khu có ánh sáng tính sẵn → file dữ liệu.
const AREAS := {"res://levels/level1/beehive_interior.tscn": "res://assets/meshes/beehive/interior/baked_light.res"}
## Lớp hình chỉ dành cho vật đã có sẵn ánh sáng, để đèn của khu bỏ qua chúng.
const LAYER := 20
## Khối dày hơn ngần này thì thôi đổ bóng (chỉ có lớp ô tổ ong ốp trên vách; chính vách vẫn đổ bóng).
const SHADOW_MAX_VERTICES := 100_000
const HEAD := "#include \"res://assets/shaders/world/baked_light.gdshaderinc\"\n\n"
const FLOOR_SHADER := "res://assets/shaders/world/baked_floor.gdshader"

## Đường dẫn mesh → mỗi đỉnh 4 byte (căn bậc hai của ánh sáng / scale; byte cuối bỏ trống).
@export var light := {}
## Đường dẫn mesh → ánh sáng ứng với byte 255.
@export var scale := {}

static var _areas := {}
static var _meshes := {}
static var _shaders := {}


## Gọi cho mỗi node vừa vào cây, trước lần vẽ đầu tiên.
static func apply(node: Node) -> void:
	if node is not OmniLight3D and node is not MeshInstance3D:
		return
	var area := node.owner
	while area != null and not AREAS.has(area.scene_file_path):
		area = area.owner
	if area == null:
		return
	if node is OmniLight3D:        # kể cả đèn của ong tinh nhuệ: sàn là một khối liền nên đèn nào chạm vào cũng bị tính cho cả sàn
		node.set("light_cull_mask", node.light_cull_mask & ~(1 << (LAYER - 1)))
	elif node is MeshInstance3D and node.mesh != null:
		var baked := lit(node.mesh, _data(area.scene_file_path))
		if baked != node.mesh:
			node.mesh = baked
			node.layers = 1 << (LAYER - 1)
			if baked.surface_get_array_len(0) > SHADOW_MAX_VERTICES:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Bản đã có sẵn ánh sáng của mesh, hoặc chính mesh đó nếu không có dữ liệu (hay mesh đã đổi mà chưa chạy lại công cụ).
static func lit(mesh: Mesh, data: BakedLight) -> Mesh:
	var path := mesh.resource_path
	if data == null or not data.light.has(path):
		return mesh
	if _meshes.has(path):
		return _meshes[path]
	var bytes: PackedByteArray = data.light[path]
	var arrays := mesh.surface_get_arrays(0)
	if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4 != bytes.size():
		return mesh
	arrays[Mesh.ARRAY_CUSTOM0] = _to_floats(bytes)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.surface_set_material(0, _material(mesh.surface_get_material(0), data.scale[path]))
	_meshes[path] = out
	return out


## Trình vẽ Compatibility của Godot 4.7 chỉ đưa byte đầu của kiểu RGBA8 tới shader (kiểu RGBA_HALF thì hai số đầu), nên phải dùng
## số thực. Nhờ Image đổi cho nhanh: một triệu số mà lặp bằng GDScript thì điện thoại đứng cả giây.
static func _to_floats(bytes: PackedByteArray) -> PackedFloat32Array:
	const WIDTH := 4096
	var count := bytes.size()
	var rows := ceili(count / 4.0 / WIDTH)
	var padded := bytes.duplicate()
	padded.resize(rows * WIDTH * 4)
	var image := Image.create_from_data(WIDTH, rows, false, Image.FORMAT_RGBA8, padded)
	image.convert(Image.FORMAT_RGBAF)
	return image.get_data().to_float32_array().slice(0, count)


static func can_bake(material: Material) -> bool:
	if material is ShaderMaterial:
		return material.shader != null and material.shader.resource_path.get_file().begins_with("hive_")
	return material is StandardMaterial3D and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL


## Vật liệu nhận ánh sáng ra sao: kiểu toon hay thường, độ nhám.
static func look_of(material: Material) -> Dictionary:
	if material is not ShaderMaterial:
		return {"toon": false, "rough": 1.0}
	return {"toon": material.shader.code.contains("diffuse_toon"), "rough": float(material.get_shader_parameter(&"roughness_val"))}


## Shader cũ, cộng thêm ánh sáng tính sẵn. Rỗng nếu shader không có hình dạng quen thuộc.
static func with_light(code: String) -> String:
	var vertex := code.find("void vertex() {")
	var end := code.rfind("}")
	if vertex < 0 or end < vertex or code.find("void fragment() {") < vertex:
		return ""
	return code.substr(0, vertex) + HEAD + "void vertex() {\n\tv_baked_light = baked_light(CUSTOM0);" \
		+ code.substr(vertex + "void vertex() {".length(), end - vertex - "void vertex() {".length()) \
		+ "\tEMISSION = add_baked_light(EMISSION, ALBEDO, v_baked_light);\n}\n"


static func _data(area: String) -> BakedLight:
	if not _areas.has(area):
		_areas[area] = load(AREAS[area]) if ResourceLoader.exists(AREAS[area]) else null
	return _areas[area]


static func _material(from: Material, top: float) -> ShaderMaterial:
	var out: ShaderMaterial
	if from is ShaderMaterial:
		out = from.duplicate()
		var path: String = from.shader.resource_path
		if not _shaders.has(path):
			_shaders[path] = Shader.new()
			_shaders[path].code = with_light(from.shader.code)
		out.shader = _shaders[path]
	else:
		out = ShaderMaterial.new()
		out.shader = load(FLOOR_SHADER)
		out.set_shader_parameter(&"albedo_texture", from.albedo_texture)
		out.set_shader_parameter(&"albedo_color", from.albedo_color)
	out.set_shader_parameter(&"baked_scale", top)
	return out
