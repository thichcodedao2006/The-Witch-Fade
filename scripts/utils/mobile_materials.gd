## Gói điện thoại: bỏ ảnh gồ ghề, độ nhám, kim loại và bóng khe khỏi vật liệu. Từ camera cao trên màn hình điện thoại không
## nhận ra, mà mỗi loại ảnh kéo theo shader riêng (dịch 0,1–1 giây mỗi cái trên Samsung A51) và tốn thêm lượt đọc ảnh.
## Ô đất phẳng thì thôi đổ bóng, tán cây bớt lá bị che. Chỉ đổi trong bộ nhớ lúc chạy, file vật liệu giữ nguyên.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name MobileMaterials
extends RefCounted

## Từ độ nhám này trở lên thì bỏ phần tính độ bóng.
const MATTE := 0.7
const FLAT_HEIGHT := 0.6
const FLAT_WIDTH := 1.5

const WIND := &"wind_strength"

static var _done := {}


## Từ giờ, vật nào vào cây scene thì vật liệu của nó được làm gọn ngay, trước khi vẽ lần đầu.
static func watch(tree: SceneTree) -> void:
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


static func simplify(material: Material) -> void:
	# Lá rung theo gió phải tính lại từng đỉnh của mọi cây ở mỗi lượt vẽ (cảnh, nắng, bóng).
	if material is ShaderMaterial and material.get_shader_parameter(WIND) != null:
		material.set_shader_parameter(WIND, 0.0)
	var m := material as BaseMaterial3D
	if m == null or _done.has(m.get_instance_id()):
		return
	_done[m.get_instance_id()] = true
	m.normal_enabled = false
	m.normal_texture = null
	m.ao_enabled = false
	m.ao_texture = null
	m.roughness_texture = null
	if m.metallic_texture != null:      # độ kim loại nằm trong ảnh: bỏ ảnh mà giữ số 1.0 thì cả vật thành kim loại đen
		m.metallic_texture = null
		m.metallic = 0.0
	if m.roughness >= MATTE:            # nhám sẵn: vệt sáng phản chiếu gần như không thấy, mà mỗi điểm ảnh vẫn phải tính
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED


## Vật liệu này đã đúng ý, đừng sửa nữa.
static func leave_alone(material: Material) -> void:
	_done[material.get_instance_id()] = true


static func _on_node_added(node: Node) -> void:
	BakedLight.apply(node)
	if node is MeshInstance3D:
		_mesh(node.mesh)
		simplify(node.material_override)
		simplify(node.material_overlay)
		for i in node.get_surface_override_material_count():
			simplify(node.get_surface_override_material(i))
	elif node is GridMap:
		if node.mesh_library != null:
			for id: int in node.mesh_library.get_item_list():
				_mesh(node.mesh_library.get_item_mesh(id))
			_flat_tiles_cast_no_shadow(node.mesh_library)
			_thin_leaves(node.mesh_library)
	elif node is MultiMeshInstance3D:
		if node.multimesh != null:
			_mesh(node.multimesh.mesh)
		simplify(node.material_override)
	elif node is CPUParticles3D:
		_mesh(node.mesh)
		simplify(node.material_override)
	elif node is GPUParticles3D:
		for i: int in node.draw_passes:
			_mesh(node.get_draw_pass_mesh(i))
		simplify(node.material_override)


## Ô đất phẳng (rộng hơn nhiều so với cao) không đổ bóng: bóng của nó nằm ngay dưới nó, không ai thấy, mà mỗi loại ô là một
## lệnh vẽ thêm vào bản đồ bóng nắng ở mỗi khung hình. Phải đặt trước khi GridMap dựng các khối.
static func _flat_tiles_cast_no_shadow(library: MeshLibrary) -> void:
	if _done.has(library.get_instance_id()):
		return
	_done[library.get_instance_id()] = true
	for id in library.get_item_list():
		var mesh := library.get_item_mesh(id)
		if mesh == null:
			continue
		var size := mesh.get_aabb().size
		if size.y < FLAT_HEIGHT and minf(size.x, size.z) > FLAT_WIDTH:
			library.set_item_mesh_cast_shadow(id, RenderingServer.SHADOW_CASTING_SETTING_OFF)


## Cây lá dày: bỏ các thẻ lá bị che khuất trong tán (xem MobileLeaves).
static func _thin_leaves(library: MeshLibrary) -> void:
	for id in library.get_item_list():
		var mesh := library.get_item_mesh(id)
		var light := MobileLeaves.thin(library.get_item_name(id), mesh)
		if light != mesh:
			library.set_item_mesh(id, light)


static func _mesh(mesh: Mesh) -> void:
	if mesh == null or _done.has(mesh.get_instance_id()):
		return
	_done[mesh.get_instance_id()] = true
	for i in mesh.get_surface_count():
		simplify(mesh.surface_get_material(i))
