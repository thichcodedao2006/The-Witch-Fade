extends MeshInstance3D
## Bản điện thoại của StagSeedTrail: mọi vệt bay trong một map chung một lưới, một lệnh vẽ. Súng hạt giai đoạn 3 có hơn 20 vệt
## cùng lúc; mỗi vệt tự làm mượt rồi dựng lại lưới riêng 30 lần mỗi giây thì trên Samsung A51 boss chỉ còn 11 FPS.
## Vệt chỉ dài 0,16 giây bay nên nối thẳng các mẫu là đủ, nhìn không khác đường làm mượt (stag_trail_check).
## StagSeedTrail.follow() tự dùng, không gọi trực tiếp.

const NAME := "_StagTrailBatch"

var _trails: Array[StagSeedTrail] = []
var _imesh := ImmediateMesh.new()


static func add(parent: Node, trail: StagSeedTrail) -> void:
	var batch := parent.get_node_or_null(NAME)
	if batch == null:
		batch = new()
		batch.name = NAME
		parent.add_child(batch)
	batch._trails.append(trail)
	batch.set_physics_process(true)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	process_physics_priority = 100          # lấy mẫu sau khi mọi hạt đã bay xong nhịp này
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = StagSeedTrail.make_material()


func _physics_process(delta: float) -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var begun := false
	for i in range(_trails.size() - 1, -1, -1):
		var t := _trails[i]
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			_trails.remove_at(i)
		elif t.sample(delta) and cam:
			if not begun:
				_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			_strip(t, cam.global_position, begun)
			begun = true
	if begun:
		_imesh.surface_end()
	if _trails.is_empty():
		set_physics_process(false)


func _strip(t: StagSeedTrail, eye: Vector3, joined: bool) -> void:
	var pts := t.points
	var last := pts.size() - 1
	var w_head := t.width_px * t.px_scale * t.pixel * 0.5
	var w_tail := t.px_scale * t.pixel * 0.5
	for i in last + 1:
		var p := pts[i]
		var u := 1.0 - t.age(i)                                 # 1 = đầu (sát hạt), 0 = đuôi
		var along := pts[maxi(i - 1, 0)] - pts[mini(i + 1, last)]
		if along.is_zero_approx():                              # hạt đứng yên một nhịp
			along = Vector3.UP
		var side := along.cross(eye - p).normalized() * lerpf(w_tail, w_head, u)
		_imesh.surface_set_color(t.color_at(u))
		if i == 0 and joined:                                   # nối sang vệt kế bằng hai tam giác dẹt, không vẽ ra gì
			_imesh.surface_add_vertex(p + side)
		_imesh.surface_add_vertex(p + side)
		_imesh.surface_add_vertex(p - side)
		if i == last:
			_imesh.surface_add_vertex(p - side)
