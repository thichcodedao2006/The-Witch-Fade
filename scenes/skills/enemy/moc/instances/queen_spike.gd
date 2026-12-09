class_name QueenSpike
extends Projectile3D

## Gai Ong chúa (spec "Đánh xa" / "Bắn gai độc", manifest spr_spike_*):
## - Rời STING ở độ cao thấp rồi nâng lên rise_height (ngang thân người chơi) trong rise_dist mét đầu.
## - Đổi frame lấp lánh mỗi 18 px quãng bay; vệt bay trail_points điểm (đầu sáng → màu gai, đậm dần về mũi).
## - Quầng p_glow_soft quanh thân + p_glow_ground dưới đất; gai độc thêm khói tím + giọt độc khi bay.
## - Hết tầm hoặc ra khỏi sàn đấu trường (tia xuống không trúng sàn): dừng tại điểm cuối còn sàn,
##   không bay ra khoảng trống bên ngoài.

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
var _trail: Array[Vector3] = []
var _trail_mesh: MeshInstance3D
var _imesh: ImmediateMesh
var _ground_glow: Node3D
var _sprite: AnimatedSprite3D

func _ready() -> void:
	super._ready()
	_sprite = visual.get_node_or_null(^"Sprite") as AnimatedSprite3D if visual else null
	if _sprite:
		_sprite.stop()
	_has_floor = _probe_floor(global_position)
	_start_h = global_position.y - _floor_y if _has_floor else rise_height
	_last_floor_pos = global_position
	var k := _size_k()
	# Quầng thân r 18 px a 0,65 (p_glow_soft bán kính 32 px).
	var g := QueenFx.glow(visual if visual else self, &"p_glow_soft", global_position, 0.0, 18.0 / 32.0 * k,
		Color(color, 0.65))
	if g:
		g.position = Vector3.ZERO
	# Quầng đất r 14 px a 0,4.
	_ground_glow = QueenFx.glow(self, &"p_glow_ground", global_position, 0.0, 14.0 * QueenFx.PX * k,
		Color(color, 0.4))
	if _ground_glow:
		_ground_glow.top_level = true
	if poison_fx:
		# Khói tím 35 %/frame (~21/s), giọt độc 12 %/frame (~7/s): phun liên tục theo gai.
		QueenFx.burst(self, &"p_smoke_puff", global_position, 21, 0.6, 1.0, 0.4, 1.2,
			Color(0.67, 0.35, 1.0, 0.45), 60.0, Vector3.UP, true, 2.0, -1.0)
		QueenFx.burst(self, &"p_droplet_poison", global_position, 7, 0.3, 0.9, -9.0, 1.5,
			Color.WHITE, 20.0, Vector3.DOWN, false, 1.0, -1.0)
	_trail_mesh = MeshInstance3D.new()
	_imesh = ImmediateMesh.new()
	_trail_mesh.mesh = _imesh
	_trail_mesh.top_level = true
	_trail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mesh.material_override = mat
	add_child(_trail_mesh)
	_trail_mesh.global_transform = Transform3D.IDENTITY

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
	_trail.push_front(p)
	while _trail.size() > trail_points:
		_trail.pop_back()
	_draw_trail()

## Dải quay về camera: đuôi mờ → mũi đậm, mũi gần trắng.
func _draw_trail() -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or _trail.size() < 2:
		return
	var w := trail_width_px * QueenFx.PX * _size_k()
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail.size()
	for i in n:
		var p := _trail[i]
		var along := (_trail[maxi(i - 1, 0)] - _trail[mini(i + 1, n - 1)]).normalized()
		var side := along.cross((cam.global_position - p).normalized()).normalized() * w * 0.5
		var k := 1.0 - float(i) / float(n - 1)
		var c := Color.WHITE.lerp(color, clampf(1.0 - k, 0.0, 1.0) + 0.3)
		c.a = 0.9 * k
		var taper := lerpf(0.3, 1.0, k)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p + side * taper)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p - side * taper)
	_imesh.surface_end()
