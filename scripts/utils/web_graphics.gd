## Giảm đồ họa khi chạy trên trình duyệt. Chỉ gọi khi OS.has_feature("web"); không sửa scene hay tài nguyên gốc.
## Số đo trên web (tải GPU): trời động 36%, bóng nắng 35%, SSAO 7%.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name WebGraphics
extends RefCounted

## Bóng nắng được GIỮ trên web (thiếu bóng thì hình phẳng, mất không khí), chỉ hạ chất lượng.
## Tầm bóng tính từ camera, mà camera chơi cách người chơi 42 m: dưới khoảng 55 m là mất hết bóng trong hình.
const SUN_SHADOW_DISTANCE := 60.0
## Cạnh ảnh bóng (điểm ảnh). Bản PC dùng 4096.
const SUN_SHADOW_SIZE := 2048
## Điện thoại: 1024 → 512 làm khung hình ở chỗ nhiều cây nhanh hơn 22% trên Samsung A51 (tắt hẳn bóng cũng chỉ 27%), viền bóng
## mềm hơn một chút. Bóng vẫn đủ hình nhà, cây, nhân vật; đừng hạ nữa.
const SUN_SHADOW_SIZE_MOBILE := 512
## WorldEnvironment có trời động: set_sky() bật / tắt trời của nhóm này.
const SKY_GROUP := &"web_sky"


## Gọi một lần cho mỗi khu, ngay sau khi scene vào cây.
static func apply(area: Node) -> void:
	for we: WorldEnvironment in area.find_children("*", "WorldEnvironment", true, false):
		if we.environment == null:
			continue
		var env := we.environment.duplicate() as Environment
		env.ssao_enabled = false
		if env.background_mode == Environment.BG_SKY:
			env.background_color = _horizon_color(env)
			env.background_mode = Environment.BG_COLOR
			we.add_to_group(SKY_GROUP)
		we.environment = env
	for sun: DirectionalLight3D in area.find_children("*", "DirectionalLight3D", true, false):
		sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, SUN_SHADOW_DISTANCE)
		if MobileWeb.active():      # hang ong để mặc định 4 lớp: mọi khối bị vẽ thêm 4 lần. Mộc Quốc và rừng vốn đã 1 lớp.
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	RenderingServer.directional_shadow_atlas_set_size(shadow_size(), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)


static func shadow_size() -> int:
	return SUN_SHADOW_SIZE_MOBILE if MobileWeb.active() else SUN_SHADOW_SIZE


## Camera chơi luôn nhìn xuống, không bao giờ thấy trời. Camera cutscene thì có (trận Mộc Hươu, nghi lễ…):
## bật trời thật trong lúc đó.
static func set_sky(tree: SceneTree, on: bool) -> void:
	for we: WorldEnvironment in tree.get_nodes_in_group(SKY_GROUP):
		we.environment.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR


static func _horizon_color(env: Environment) -> Color:
	var mat := env.sky.sky_material as ShaderMaterial if env.sky else null
	var color: Variant = mat.get_shader_parameter(&"sky_horizon_color") if mat else null
	return color if color is Color else env.background_color
