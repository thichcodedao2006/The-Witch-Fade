class_name ItemFlyVfx
extends Node3D

## Hiệu ứng icon vật phẩm bay, chỉ để nhìn (không đụng tới túi đồ hay máu):
##   collect(): vật nhặt được nảy lên lệch trái / phải → bay vào người chơi → tỏa vài hạt sáng.
##   drink():   bình thuốc bay từ người lên trên đầu → tan ra → hạt "+" hồi máu / mana quanh người.
## Tự xóa khi chạy xong. Dùng cùng kiểu vật liệu với hit_effect và level_up_vfx
## nên shader đã được làm nóng sẵn ở màn hình tải.

## Độ cao ngực người chơi so với chân (mét): điểm vật phẩm bay vào.
const CHEST := Vector3(0.0, 1.0, 0.0)
const PICKUP_COLOR := Color(1.0, 0.7, 0.25)
const HEAL_COLOR := Color(0.12, 0.85, 0.22)
const MANA_COLOR := Color(0.08, 0.35, 1.0)

static var _dot_tex: ImageTexture
static var _plus_tex: ImageTexture

var _target: Node3D
var _icon: Sprite3D
var _apex := Vector3.ZERO
var _side := Vector3.ZERO


## Vật phẩm ở `from` (tọa độ thế giới) bay vào `player`. `parent` là node của map để gắn hiệu ứng vào.
static func collect(parent: Node, item_id: StringName, from: Vector3, player: Node3D) -> void:
	var data := ItemDB.get_item(item_id)
	if parent == null or player == null or data == null or data.icon == null:
		return
	var vfx := ItemFlyVfx.new()
	parent.add_child(vfx)
	vfx.global_position = from
	vfx._target = player
	vfx._make_icon(data.icon, 1.0)
	vfx._play_collect()


## Bình thuốc `data` bay lên từ người chơi rồi hiện hiệu ứng hồi.
static func drink(player: Node3D, data: ConsumableData) -> void:
	if player == null or data == null or data.icon == null:
		return
	var vfx := ItemFlyVfx.new()
	player.add_child(vfx)                        # con của người chơi nên tự đi theo
	vfx.position = CHEST
	vfx._make_icon(data.icon, 0.85)
	vfx._play_drink(HEAL_COLOR if data.heal_health > 0.0 else MANA_COLOR)


func _make_icon(tex: Texture2D, height: float) -> void:
	_icon = Sprite3D.new()
	_icon.texture = tex
	_icon.pixel_size = height / tex.get_height()  # icon 32 hay 64 px đều hiện cùng cỡ
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_icon)


# ------------------ Nhặt đồ ------------------

func _play_collect() -> void:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	# Vật nằm bên nào của người chơi thì văng ra bên đó rồi mới vòng lại; ngay trước mặt thì ngẫu nhiên.
	var offset := right.dot(global_position - _target.global_position)
	_side = right * (signf(offset) if absf(offset) > 0.2 else [-1.0, 1.0].pick_random())
	_apex = global_position + _side * 0.8 + Vector3.UP * 1.2

	var tw := create_tween()
	tw.tween_property(self, ^"global_position", _apex, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_fly_to_target, 0.0, 1.0, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_icon, ^"scale", Vector3.ONE * 0.4, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_on_collected)
	tw.tween_interval(0.6)                       # chờ hạt tan hết
	tw.tween_callback(queue_free)


## Đọc vị trí người chơi mỗi frame nên đang chạy vẫn bay trúng.
func _fly_to_target(t: float) -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		return
	var pos := _apex.lerp(_target.global_position + CHEST, t)
	global_position = pos + _side * sin(t * PI) * 0.35


func _on_collected() -> void:
	_icon.hide()
	AudioManager.play_ui(&"item_pickup")         # chưa có cue này trong sound_library thì im lặng
	if is_instance_valid(_target) and _target.is_inside_tree():
		reparent(_target)                        # hạt sáng đi theo người chơi
	_burst(_dot(), PICKUP_COLOR, 12, 0.3, 0.45)


# ------------------ Uống bình ------------------

func _play_drink(color: Color) -> void:
	AudioManager.play_ui(&"ui_use_item")
	_icon.scale = Vector3.ONE * 0.3
	_icon.position.z = 0.4                       # nhích về phía camera để không lún vào người
	var tw := create_tween()
	tw.tween_property(_icon, ^"position:y", 2.1, 0.34) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_icon, ^"scale", Vector3.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.08)
	tw.tween_property(_icon, ^"scale", Vector3.ONE * 0.05, 0.1)
	tw.tween_callback(_on_drunk.bind(color))
	tw.tween_interval(1.1)
	tw.tween_callback(queue_free)


func _on_drunk(color: Color) -> void:
	_icon.hide()
	_rise(color)


# ------------------ Hạt ------------------

## Vài hạt tỏa ra quanh ngực rồi tắt nhanh.
func _burst(tex: Texture2D, color: Color, amount: int, size: float, life: float) -> void:
	var p := _particles(tex, color, amount, size, life)
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.2
	p.damping_min = 2.5
	p.damping_max = 3.5
	p.gravity = Vector3.ZERO
	p.emitting = true


## Hạt "+" bay lên chậm quanh người.
func _rise(color: Color) -> void:
	var p := _particles(_plus(), color, 12, 0.3, 0.8)
	p.position = Vector3(0.0, -0.6, 0.0)
	p.explosiveness = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.8
	p.emission_ring_radius = 0.75
	p.emission_ring_inner_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.6
	p.gravity = Vector3.ZERO
	p.emitting = true


func _particles(tex: Texture2D, color: Color, amount: int, size: float, life: float) -> CPUParticles3D:
	var mat := MaterialBank.shared([&"item_fly", tex], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		return m)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = mat

	# Mờ dần đều, không nhấp nháy.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	fade.colors = PackedColorArray([color, Color(color, 0.8), Color(color, 0.0)])

	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.local_coords = true
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.1
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Hai ảnh hạt chỉ vẽ một lần cho cả phiên chơi.
static func _dot() -> ImageTexture:
	if _dot_tex == null:
		_dot_tex = _draw_tex(func(u: float, v: float) -> float:
			return clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0))
	return _dot_tex


static func _plus() -> ImageTexture:
	if _plus_tex == null:
		_plus_tex = _draw_tex(func(u: float, v: float) -> float:
			var a := absf(u)
			var b := absf(v)
			return 1.0 if minf(a, b) < 0.24 and maxf(a, b) < 0.8 else 0.0)
	return _plus_tex


static func _draw_tex(alpha_at: Callable) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var a: float = alpha_at.call((x + 0.5) / 16.0 - 1.0, (y + 0.5) / 16.0 - 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)
