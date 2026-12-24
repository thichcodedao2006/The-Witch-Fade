@tool
class_name MistBank
extends Path3D

## Màn sương che khuất phía bên kia ranh giới, chạy dọc một đường cong (kéo điểm của Path3D trong Editor).
## Gồm các lớp đứng xếp sau nhau theo bề ngang và / hoặc các lớp nằm xếp chồng theo chiều cao. Nhân vật đi vào thì
## mờ dần theo số lớp ở trước mặt. Tất cả là một mesh (1 draw call), trôi trong shader, không dùng _process.

const SHADER := preload("res://assets/shaders/world/mist_bank.gdshader")
const STEP := 2.0            # khoảng cách giữa hai cột đỉnh dọc đường cong (m)

@export var height: float = 12.0:
	set(v):
		height = v
		_rebuild()
## Bề ngang vùng sương (m), chia đều hai bên đường cong.
@export var width: float = 10.0:
	set(v):
		width = v
		_rebuild()
## Lớp đứng: che những gì ở phía sau khi nhìn ngang.
@export_range(0, 8) var wall_layers: int = 4:
	set(v):
		wall_layers = v
		_rebuild()
## Lớp nằm: che mặt đất khi camera nhìn từ trên xuống (phía gần camera).
@export_range(0, 8) var blanket_layers: int = 0:
	set(v):
		blanket_layers = v
		_rebuild()
## Độ đục của mỗi lớp. 4 lớp × 0,5 che khoảng 94%.
@export_range(0.0, 1.0, 0.01) var density: float = 0.5:
	set(v):
		density = v
		_rebuild()
## Hai đầu dải sương mờ dần trong đoạn này (m).
@export var end_fade: float = 10.0:
	set(v):
		end_fade = v
		_rebuild()
@export var mist_color: Color = Color(0.62, 0.69, 0.67):
	set(v):
		mist_color = v
		_rebuild()

static var _noise: NoiseTexture2D

var _view: MeshInstance3D


func _ready() -> void:
	if Engine.is_editor_hint():
		curve_changed.connect(_rebuild)
	_rebuild()


## Các lớp sương: lệch ngang so với đường cong, cao so với mặt đất, bề rộng của lớp nằm (0 = lớp đứng).
static func sheets(walls: int, blankets: int, wide: float, tall: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in walls:
		var k := 0.5 if walls == 1 else float(i) / (walls - 1)
		out.append({"side": (k - 0.5) * wide, "up": 0.0, "span": 0.0, "strength": 1.0})
	for i in blankets:
		var k := float(i + 1) / blankets
		# Lớp cao lùi vào trong: nhìn nghiêng thấy sương dốc lên, không phải một mặt bàn.
		out.append({"side": wide * 0.16 * (k - 1.0 / blankets), "up": tall * k, "span": wide * (1.0 - 0.3 * k), "strength": 1.0})
	return out


## Mesh của mọi lớp. Vector ngang = bên phải khi đi theo đường cong.
static func build_mesh(path: Curve3D, layers: Array[Dictionary], tall: float, fade: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if path == null or path.point_count < 2 or layers.is_empty():
		return mesh
	var length := path.get_baked_length()
	var columns := maxi(ceili(length / STEP), 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in layers.size():
		var sheet := layers[layer]
		var lying: bool = sheet.span > 0.0
		for i in columns + 1:
			var at := length * i / columns
			var ahead := path.sample_baked(minf(at + 4.0, length)) - path.sample_baked(maxf(at - 4.0, 0.0))
			var side := Vector3(-ahead.z, 0.0, ahead.x).normalized()
			var base := path.sample_baked(at) + side * float(sheet.side) + Vector3.UP * float(sheet.up)
			var end := 1.0 if fade <= 0.0 else smoothstep(0.0, fade, minf(at, length - at))
			for v in 2:
				st.set_color(Color(0.0 if lying else 1.0, sheet.strength, 0.0))
				st.set_uv(Vector2(at, v))
				st.set_uv2(Vector2(layer * 0.37, end))
				st.add_vertex(base + (side * (v - 0.5) * float(sheet.span) if lying else Vector3.UP * v * tall))
		var first := layer * (columns + 1) * 2
		for i in columns:
			for k: int in [0, 1, 2, 2, 1, 3]:
				st.add_index(first + i * 2 + k)
	return st.commit(mesh)


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _view == null:
		_view = MeshInstance3D.new()
		_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_view)                      # không đặt owner: không lưu vào .tscn
	_view.mesh = build_mesh(curve, sheets(wall_layers, blanket_layers, width, height), height, end_fade)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 1                  # sau lớp bóng mây (CloudShadowOverlay), để bóng mây không in lên sương
	mat.set_shader_parameter("mist_color", mist_color)
	mat.set_shader_parameter("density", density)
	mat.set_shader_parameter("extent", Vector2(height, width))
	mat.set_shader_parameter("noise_tex", _noise_texture())
	_view.material_override = mat


static func _noise_texture() -> NoiseTexture2D:
	if _noise == null:
		var source := FastNoiseLite.new()
		source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		source.frequency = 0.02
		source.fractal_octaves = 3
		_noise = NoiseTexture2D.new()
		_noise.width = 128
		_noise.height = 128
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = source
	return _noise
