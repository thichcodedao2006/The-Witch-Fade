extends MeshInstance3D
## Bản điện thoại của vệt gai ong chúa: mọi gai trong một map chung một lưới, một lệnh vẽ. Gai bay thẳng nên cả vệt chỉ cần tính
## hướng quay về camera một lần; hình khớp bản máy tính (queen_spike_check). QueenSpike tự dùng, không gọi trực tiếp.

const NAME := "_QueenTrailBatch"

var _spikes: Array[QueenSpike] = []
var _imesh := ImmediateMesh.new()
## [màu, số điểm] → màu từng điểm từ mũi tới đuôi. Mọi gai cùng loại giống nhau.
static var _shades := {}


static func add(parent: Node, spike: QueenSpike) -> void:
	var batch := parent.get_node_or_null(NAME)
	if batch == null:
		batch = new()
		batch.name = NAME
		parent.add_child(batch)
	if not batch._spikes.has(spike):          # vừa tan đã được lấy từ kho ra bắn lại
		batch._spikes.append(spike)
	batch.set_physics_process(true)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	process_physics_priority = 100          # vẽ sau khi mọi gai đã bay xong nhịp này
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = QueenSpike.trail_material()


func _physics_process(_delta: float) -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var begun := false
	for i in range(_spikes.size() - 1, -1, -1):
		var s := _spikes[i]
		if not is_instance_valid(s) or s.is_queued_for_deletion() or not s.is_inside_tree():
			_spikes.remove_at(i)
		elif cam and s.trail.size() >= 2:
			if not begun:
				_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			_strip(s, cam.global_position, begun)
			begun = true
	if begun:
		_imesh.surface_end()
	if _spikes.is_empty():
		set_physics_process(false)


func _strip(s: QueenSpike, eye: Vector3, joined: bool) -> void:
	var pts := s.trail
	var last := pts.size() - 1
	var mid := pts[last / 2]
	var side := (pts[0] - pts[last]).cross(eye - mid).normalized() * s.trail_half_width()
	var shades := _shades_of(s.color, last)
	for i in last + 1:
		var p := pts[i]
		var out := side * lerpf(1.0, 0.3, float(i) / last)
		_imesh.surface_set_color(shades[i])
		if i == 0 and joined:                       # nối sang vệt kế bằng hai tam giác dẹt, không vẽ ra gì
			_imesh.surface_add_vertex(p + out)
		_imesh.surface_add_vertex(p + out)
		_imesh.surface_add_vertex(p - out)
		if i == last:
			_imesh.surface_add_vertex(p - out)


static func _shades_of(color: Color, last: int) -> PackedColorArray:
	var key := [color, last]
	if not _shades.has(key):
		var list := PackedColorArray()
		for i in last + 1:
			list.append(QueenSpike.trail_shade(color, 1.0 - float(i) / last))
		_shades[key] = list
	return _shades[key]
