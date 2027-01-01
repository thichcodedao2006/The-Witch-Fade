class_name QueenSpike
extends Projectile3D

## Gai Ong chúa (spec "Đánh xa" / "Bắn gai độc", manifest spr_spike_*):
## - Rời STING ở độ cao thấp rồi nâng lên rise_height (ngang thân người chơi) trong rise_dist mét đầu.
## - Đổi frame lấp lánh mỗi 18 px quãng bay; vệt bay trail_points điểm (đầu sáng → màu gai, đậm dần về mũi).
## - Quầng p_glow_soft quanh thân + p_glow_ground dưới đất; gai độc thêm khói tím + giọt độc khi bay.
## - Hết tầm hoặc ra khỏi sàn đấu trường (tia xuống không trúng sàn): dừng tại điểm cuối còn sàn,
##   không bay ra khoảng trống bên ngoài.
## - Bắn xong về kho (PoolManager), lần sau dùng lại cả quầng sáng và khói: tạo mới mỗi viên mất khoảng 10 ms trên Samsung A51.
## Gói điện thoại: node này chỉ giữ các điểm của vệt, QueenTrailBatch vẽ vệt của mọi gai trong một lưới.

const BATCH := "res://scenes/skills/enemy/moc/instances/queen_trail_batch.gd"

const SPARKLE_PX := 18.0

@export var color := Color(0.7, 0.35, 1.0)
@export var poison_fx := true
@export var trail_points := 7
@export var trail_width_px := 3.0
## Độ cao bay ổn định so với mặt sàn (m) và quãng nâng từ STING lên (m).
@export var rise_height := 1.06
@export var rise_dist := 2.2
@export_flags_3d_physics var floor_mask := 1

var _start_h := 0.0
var _floor_y := 0.0
var _has_floor := false
var _last_floor_pos := Vector3.ZERO
## Các điểm của vệt bay, mũi đứng đầu.
var trail: Array[Vector3] = []
var _trail_mesh: MeshInstance3D
var _imesh: ImmediateMesh
var _body_glow: Node3D
var _ground_glow: Node3D
var _smoke: Array[CPUParticles3D] = []
## Hình, cỡ gốc trong scene: lấy từ kho ra thì đặt lại (gai to, gai xuyên đổi hình).
var _look := {}
## Đã trúng ai chưa (trúng rồi thì không cắm đất nữa).
var hit_someone := false
## Mỗi lần lấy ra từ kho tăng 1, xem is_live().
var pool_gen := 0
var _sprite: AnimatedSprite3D

func _ready() -> void:
	super._ready()
	_sprite = visual.get_node_or_null(^"Sprite") as AnimatedSprite3D if visual else null
	_look = {
		"scale": visual.scale if visual else Vector3.ONE,
		"anim": _sprite.animation if _sprite else &"",
		"offset": _sprite.offset if _sprite else Vector2.ZERO,
		"trail": trail_points,
	}
	# Quầng thân a 0,65 và quầng đất a 0,4; cỡ đặt trong launch().
	_body_glow = QueenFx.glow(visual if visual else self, &"p_glow_soft", global_position, 0.0, 1.0, Color(color, 0.65))
	if _body_glow:
		_body_glow.position = Vector3.ZERO
	_ground_glow = QueenFx.glow(self, &"p_glow_ground", global_position, 0.0, 1.0, Color(color, 0.4))
	if _ground_glow:
		_ground_glow.top_level = true
	if poison_fx:
		# Khói tím 35 %/frame (~21/s), giọt độc 12 %/frame (~7/s): phun liên tục theo gai.
		_smoke.append(QueenFx.burst(self, &"p_smoke_puff", global_position, 21, 0.6, 1.0, 0.4, 1.2,
			Color(0.67, 0.35, 1.0, 0.45), 60.0, Vector3.UP, true, 2.0, -1.0))
		_smoke.append(QueenFx.burst(self, &"p_droplet_poison", global_position, 7, 0.3, 0.9, -9.0, 1.5,
			Color.WHITE, 20.0, Vector3.DOWN, false, 1.0, -1.0))
	if not MobileWeb.active():
		_trail_mesh = MeshInstance3D.new()
		_imesh = ImmediateMesh.new()
		_trail_mesh.mesh = _imesh
		_trail_mesh.top_level = true
		_trail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_mesh.material_override = trail_material()
		add_child(_trail_mesh)
		_trail_mesh.global_transform = Transform3D.IDENTITY
	if not has_meta(PoolManager.META_KEY):
		launch()

## Bắt đầu bay, sau khi skill gán xong hướng, tốc độ, tầm, cỡ, hình. Lấy từ kho ra thì phải gọi; tự add_child thì khỏi.
func launch() -> void:
	_done = false
	hit_someone = false
	_travelled = 0.0
	_velocity = direction.normalized() * speed
	trail.clear()
	if _sprite:
		_sprite.stop()
	if visual:
		_visual_scale = visual.scale
		_orient_visual()
	_has_floor = _probe_floor(global_position)
	_start_h = global_position.y - _floor_y if _has_floor else rise_height
	_last_floor_pos = global_position
	# Quầng thân r 18 px (p_glow_soft bán kính 32 px), quầng đất r 14 px.
	var k := _size_k()
	if _body_glow:
		_body_glow.scale = Vector3.ONE * (18.0 / 32.0 * k)
	if _ground_glow:
		QueenFx.lay_flat(_ground_glow, global_position, 14.0 * QueenFx.PX * k, &"p_glow_ground")
	for p in _smoke:
		p.restart()
		p.emitting = true
	if _imesh:
		_imesh.clear_surfaces()
	else:
		load(BATCH).add(get_parent(), self)

## Viên bắn ở lượt gen còn đang bay không. Chỗ nào giữ viên gai qua nhiều frame thì nhớ pool_gen lúc bắn: viên về kho rồi có thể
## đã được bắn lại.
func is_live(gen: int) -> bool:
	return pool_gen == gen and not _done and is_inside_tree()

## Thay cho queue_free(): trả viên gai về kho.
func despawn() -> void:
	_done = true
	PoolManager.release(self)

func _on_pool_acquire() -> void:
	pool_gen += 1
	_done = true                     # chờ launch()
	add_to_group(GROUP)
	CutsceneDirector.join_world_hold(self)
	scale = Vector3.ONE
	pierce = false
	trail_points = _look["trail"]
	trail.clear()
	if visual:
		visual.scale = _look["scale"]
	if _sprite:
		_sprite.animation = _look["anim"]
		_sprite.offset = _look["offset"]

func _on_pool_release() -> void:
	_done = true
	remove_from_group(GROUP)         # vùng chặn đạn (sương…) không thấy viên đã về kho
	remove_from_group(Constants.Groups.WORLD_HOLD)
	if has_meta(&"_hold_prev_mode"):  # bị giữ (cutscene) lúc về kho: trả process_mode gốc
		process_mode = get_meta(&"_hold_prev_mode")
		remove_meta(&"_hold_prev_mode")

func _on_reach_max_distance() -> void:
	despawn()

func _finish(effect_pos: Vector3) -> void:
	_done = true
	OneShotEffect.hit(hit_effect, get_parent(), effect_pos)
	despawn()

func _on_hitted(area: Area3D) -> void:
	hit_someone = true
	super._on_hitted(area)

static func trail_material() -> StandardMaterial3D:
	return MaterialBank.shared(&"queen_spike_trail", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)

func _physics_process(delta: float) -> void:
	if _done:
		return
	var prev := global_position
	super._physics_process(delta)
	if _done or not is_inside_tree():
		return
	# Ra khỏi sàn: quay về điểm cuối còn sàn và kết thúc ở đó.
	if not _probe_floor(global_position):
		global_position = _last_floor_pos
		_on_reach_max_distance()
		return
	_last_floor_pos = global_position
	var t := clampf(_travelled / maxf(rise_dist, 0.01), 0.0, 1.0)
	global_position.y = _floor_y + lerpf(_start_h, rise_height, t * (2.0 - t))
	_orient_visual()
	if _sprite and _sprite.sprite_frames:
		var n := _sprite.sprite_frames.get_frame_count(_sprite.animation)
		_sprite.frame = int(_travelled / (SPARKLE_PX * QueenFx.PX)) % maxi(n, 1)
	if _ground_glow:
		_ground_glow.global_position = Vector3(global_position.x, _floor_y + 0.04, global_position.z)
	if prev.distance_to(global_position) > 0.0:
		_push_trail(global_position)

## Pierce dài hơn (16 điểm), gai to 10 điểm. Skill gọi sau khi đổi sprite.
func set_trail_points(n: int) -> void:
	trail_points = n

func _probe_floor(p: Vector3) -> bool:
	var from := p + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, floor_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	_floor_y = hit.position.y
	return true

func _size_k() -> float:
	return visual.scale.x if visual else 1.0

func _push_trail(p: Vector3) -> void:
	trail.push_front(p)
	while trail.size() > trail_points:
		trail.pop_back()
	if _trail_mesh:
		_draw_trail()

func trail_half_width() -> float:
	return trail_width_px * QueenFx.PX * _size_k() * 0.5

## k: 1 = mũi (gần trắng, đậm), 0 = đuôi (màu gai, trong suốt).
static func trail_shade(tint: Color, k: float) -> Color:
	var c := Color.WHITE.lerp(tint, clampf(1.0 - k, 0.0, 1.0) + 0.3)
	c.a = 0.9 * k
	return c

## Dải quay về camera: đuôi mờ → mũi đậm, mũi gần trắng.
func _draw_trail() -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or trail.size() < 2:
		return
	var w := trail_half_width()
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := trail.size()
	for i in n:
		var p := trail[i]
		var along := (trail[maxi(i - 1, 0)] - trail[mini(i + 1, n - 1)]).normalized()
		var side := along.cross((cam.global_position - p).normalized()).normalized() * w
		var k := 1.0 - float(i) / float(n - 1)
		var c := trail_shade(color, k)
		var taper := lerpf(0.3, 1.0, k)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p + side * taper)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p - side * taper)
	_imesh.surface_end()
