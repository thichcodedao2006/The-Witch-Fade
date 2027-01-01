class_name WoodStagAssemblyFx
extends Node3D

## "Linh thú thành hình": hình Mộc Hươu được ghép lại từ các mảnh gỗ nhỏ, lơ lửng giữa không trung,
## hai mắt sáng lên, rồi lớp vỏ gỗ vỡ tung để lộ Mộc Hươu thật.
##
## Cách làm: cắt khung "đứng nhìn thẳng" của sprite Mộc Hươu thành lưới mảnh so le (kiểu xếp gạch),
## mỗi mảnh là một Sprite3D đọc đúng vùng ảnh đó (region) và nhuộm màu vỏ cây. Mọi mảnh nằm trong
## một khung (_holder) luôn quay mặt về camera, nên khi ghép xong trông y hệt sprite thật.
## Mảnh bị bỏ qua nếu gần như trong suốt (không tốn mảnh cho nền).
##
## Node này được đặt tại ĐIỂM CHÂN của Mộc Hươu (trùng gốc node WoodStag). Dùng:
##   var fx := WoodStagAssemblyFx.new()
##   world.add_child(fx); fx.global_position = feet_pos
##   await fx.assemble(3.4)
##   await fx.ignite_eyes()
##   await fx.crack(1.0)
##   fx.burst()        # tự hủy sau khi các mảnh rơi hết

signal piece_locked(locked: int, total: int)
signal assembled
signal burst_finished

## Một khung màu thật, cắt từ khung đầu của idle GĐ1: hiệu ứng đọc điểm ảnh trực tiếp nên không dùng được sheet 8-bit.
const DEFAULT_TEXTURE_PATH := "res://assets/monsters/moc/wood_stag/spritesheets_v3/wood_stag_v3_assembly_frame.png"

@export_group("Ảnh nguồn")
## Ảnh chứa khung dùng để ghép hình (mặc định: khung đầu của idle GĐ1, nhìn thẳng camera).
@export var source_texture: Texture2D
## Vùng khung trong ảnh (px).
@export var frame_rect := Rect2i(0, 0, 384, 384)
## Điểm chân trong khung (px) — trùng pivot của sprite (wood_stag_v2_phase1.json: pivot 192, 354).
@export var feet_px := Vector2(192.0, 354.0)
## Bằng pixel_size của Sprite3D Mộc Hươu để hình ghép khớp kích thước thật.
@export var pixel_size := 0.03125
## Kích thước mỗi mảnh (px của ảnh nguồn). Nhỏ hơn = nhiều mảnh hơn.
@export_range(6, 48, 1) var cell_px := 14
## Tỉ lệ điểm ảnh đặc tối thiểu để giữ một mảnh.
@export_range(0.0, 1.0, 0.01) var min_cell_coverage := 0.12

@export_group("Màu sắc")
## Màu vỏ gỗ nhuộm lên các mảnh (hình ghép trông như tượng gỗ).
@export var bark_tint := Color(0.62, 0.45, 0.30)
## Màu linh khí (ánh sáng lõi, vệt sáng khi nứt, chớp khi vỡ).
@export var spirit_color := Color(0.55, 1.0, 0.72)
## Màu hai mắt.
@export var eye_color := Color(0.62, 1.0, 0.92)
## Vị trí hai mắt trong khung (px) — đo trên idle hướng "down".
@export var eye_px: PackedVector2Array = PackedVector2Array([Vector2(182.0, 230.0), Vector2(202.0, 230.0)])

@export_group("Lơ lửng")
## Độ cao hình ghép lơ lửng so với mặt đất (m).
@export var float_height := 3.2
@export var bob_amplitude := 0.14
@export var bob_period := 2.6

@export_group("Bay ghép")
## Thời gian bay của mỗi mảnh (giây). Tổng thời gian ghép truyền vào assemble().
@export var piece_fly_time := 0.85
## Bán kính vùng các mảnh bay tới từ hai bên (m).
@export var swirl_radius := Vector2(5.5, 9.5)
## Tỉ lệ mảnh trồi lên từ mặt đất (phần còn lại xoáy vào từ hai bên).
@export_range(0.0, 1.0, 0.05) var ground_rise_ratio := 0.55

@export_group("Vỡ tung")
@export var burst_speed := Vector2(6.0, 14.0)
@export var burst_gravity := 22.0
@export var burst_life := Vector2(0.75, 1.35)

enum Mode { IDLE, ASSEMBLE, HOLD, CRACK, BURST }

class Piece:
	var sprite: Sprite3D
	var target := Vector3.ZERO
	var start := Vector3.ZERO
	var ctrl := Vector3.ZERO
	var spin := 0.0
	var delay := 0.0
	var locked := false
	var vel := Vector3.ZERO
	var ang_vel := 0.0
	var life := 1.0
	var age := 0.0
	var falling := false

var _holder: Node3D
var _pieces: Array[Piece] = []
var _mode := Mode.IDLE
var _t := 0.0
var _assemble_time := 3.4
var _crack_time := 1.0
var _locked_count := 0
var _bob_t := 0.0
var _center := Vector3.ZERO
var _core_light: OmniLight3D
var _ground_light: OmniLight3D
var _eyes: Array[MeshInstance3D] = []
var _eye_light: OmniLight3D
var _glow_quad: MeshInstance3D
var _glow_tex: GradientTexture2D


func _ready() -> void:
	if source_texture == null:
		source_texture = load(DEFAULT_TEXTURE_PATH) as Texture2D
	_holder = Node3D.new()
	_holder.name = "Holder"
	add_child(_holder)
	_holder.position = Vector3(0.0, float_height, 0.0)
	_glow_tex = _make_radial_texture()
	_build_pieces()
	_core_light = OmniLight3D.new()
	_core_light.light_color = spirit_color
	_core_light.omni_range = 14.0
	_core_light.light_energy = 0.0
	_core_light.shadow_enabled = false
	_holder.add_child(_core_light)
	_core_light.position = _center + Vector3(0.0, 0.0, 1.2)
	# Quầng sáng hắt xuống mặt đất ngay dưới móng: làm rõ khoảng trống — hình đang lơ lửng
	_ground_light = OmniLight3D.new()
	_ground_light.light_color = spirit_color
	_ground_light.omni_range = 6.5
	_ground_light.omni_attenuation = 1.4
	_ground_light.light_energy = 0.0
	_ground_light.shadow_enabled = false
	add_child(_ground_light)
	_ground_light.position = Vector3(0.0, 0.6, 0.0)
	_face_camera()


func _process(delta: float) -> void:
	_t += delta
	_bob_t += delta
	if _mode != Mode.BURST:
		var bob := sin(_bob_t * TAU / maxf(bob_period, 0.1)) * bob_amplitude
		_holder.position = Vector3(0.0, float_height + bob, 0.0)
	_face_camera()
	match _mode:
		Mode.ASSEMBLE:
			_update_assemble()
		Mode.CRACK:
			_update_crack()
		Mode.BURST:
			_update_burst(delta)


## Các mảnh lần lượt bay tới ghép thành hình (chân trước, gạc sau cùng). Chờ tới khi mảnh cuối khớp.
func assemble(duration := 3.4) -> void:
	if _pieces.is_empty():
		return
	_assemble_time = maxf(duration, piece_fly_time + 0.1)
	_prepare_paths()
	_t = 0.0
	_locked_count = 0
	_mode = Mode.ASSEMBLE
	var light_tw := create_tween().set_parallel(true)
	light_tw.tween_property(_core_light, "light_energy", 2.2, _assemble_time).set_trans(Tween.TRANS_SINE)
	light_tw.tween_property(_ground_light, "light_energy", 2.4, _assemble_time).set_trans(Tween.TRANS_SINE)
	await assembled


## Hai mắt bừng sáng (kèm vệt lóe ngang) + đèn đầu. Chờ xong nhịp sáng.
func ignite_eyes(duration := 0.5) -> void:
	_mode = Mode.HOLD
	var head := Vector3.ZERO
	for p in eye_px:
		var local := _px_to_local(p) + Vector3(0.0, 0.0, 0.08)
		head += local
		var eye := _make_glow_quad(Vector2(0.34, 0.34), eye_color, 3)
		_holder.add_child(eye)
		eye.position = local
		eye.scale = Vector3.ZERO
		_eyes.append(eye)
		var flare := _make_glow_quad(Vector2(1.9, 0.09), eye_color, 4)
		eye.add_child(flare)
	if eye_px.size() > 0:
		head /= float(eye_px.size())
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = eye_color
	_eye_light.omni_range = 6.0
	_eye_light.light_energy = 0.0
	_eye_light.shadow_enabled = false
	_holder.add_child(_eye_light)
	_eye_light.position = head + Vector3(0.0, 0.0, 0.6)

	for i in _eyes.size():
		var eye := _eyes[i]
		var etw := eye.create_tween()
		etw.tween_interval(0.06 * i)       # mắt thứ hai sáng chậm một nhịp rất ngắn
		etw.tween_property(eye, "scale", Vector3.ONE * 1.6, duration * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		etw.tween_property(eye, "scale", Vector3.ONE, duration * 0.65).set_trans(Tween.TRANS_SINE)
	var ltw := _eye_light.create_tween()
	ltw.tween_property(_eye_light, "light_energy", 3.5, duration * 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(duration + 0.06 * maxi(_eyes.size() - 1, 0)).timeout


## Vỏ gỗ rung bần bật, nứt sáng dần (vài mảnh lở rơi trước). Chờ hết duration.
func crack(duration := 1.0) -> void:
	_crack_time = maxf(duration, 0.1)
	_t = 0.0
	_mode = Mode.CRACK
	_glow_quad = _make_glow_quad(Vector2(7.5, 9.5), spirit_color, 1)
	_holder.add_child(_glow_quad)
	_glow_quad.position = _center + Vector3(0.0, 0.0, -0.3)
	_glow_quad.scale = Vector3.ONE * 0.2
	_set_quad_alpha(_glow_quad, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_core_light, "light_energy", 5.0, _crack_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_ground_light, "light_energy", 3.6, _crack_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_glow_quad, "scale", Vector3.ONE * 0.75, _crack_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_method(func(a: float) -> void: _set_quad_alpha(_glow_quad, a), 0.0, 0.55, _crack_time)
	await tw.finished


## Vỏ gỗ vỡ tung: các mảnh văng ra (có mảnh bay thẳng về phía camera), lõi sáng bùng rồi tắt.
## Không chờ; phát burst_finished và tự hủy khi các mảnh rơi hết.
func burst(strength := 1.0) -> void:
	_mode = Mode.BURST
	_t = 0.0
	for pc in _pieces:
		var d2 := Vector2(pc.target.x - _center.x, pc.target.y - _center.y)
		if d2.length() < 0.05:
			d2 = Vector2.from_angle(randf() * TAU)
		d2 = d2.normalized().rotated(randf_range(-0.45, 0.45))
		var speed := randf_range(burst_speed.x, burst_speed.y) * strength
		pc.vel = Vector3(d2.x, d2.y + 0.35, randf_range(0.15, 1.25)) * speed
		pc.ang_vel = randf_range(-16.0, 16.0)
		pc.life = randf_range(burst_life.x, burst_life.y)
		pc.age = 0.0
		pc.sprite.modulate = bark_tint.lerp(Color.WHITE, 0.35)
	for eye in _eyes:
		if is_instance_valid(eye):
			var etw := eye.create_tween()
			etw.tween_property(eye, "scale", Vector3.ONE * 3.0, 0.08)
			etw.tween_property(eye, "scale", Vector3.ZERO, 0.22)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_core_light, "light_energy", 12.0 * strength, 0.06)
	tw.chain().tween_property(_core_light, "light_energy", 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _eye_light:
		tw.tween_property(_eye_light, "light_energy", 0.0, 0.3)
	tw.tween_property(_ground_light, "light_energy", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _glow_quad:
		var gtw := _glow_quad.create_tween().set_parallel(true)
		gtw.tween_property(_glow_quad, "scale", Vector3.ONE * 2.6, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		gtw.tween_method(func(a: float) -> void: _set_quad_alpha(_glow_quad, a), 1.0, 0.0, 0.6)


## Điểm giữa thân hình ghép (toạ độ thế giới) — đặt hiệu ứng/đèn theo.
func get_core_global_position() -> Vector3:
	return _holder.to_global(_center) if _holder else global_position


## Toạ độ thế giới của điểm giữa hai mắt (đặt camera cận cảnh).
func get_eyes_global_position() -> Vector3:
	if eye_px.is_empty() or _holder == null:
		return get_core_global_position()
	var c := Vector3.ZERO
	for p in eye_px:
		c += _px_to_local(p)
	return _holder.to_global(c / float(eye_px.size()))


func get_piece_count() -> int:
	return _pieces.size()


# ============================== Dựng mảnh ==============================

func _build_pieces() -> void:
	if source_texture == null:
		push_error("WoodStagAssemblyFx: không nạp được source_texture")
		return
	var img := source_texture.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	var rect := frame_rect
	if img != null:
		var used := img.get_region(rect).get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			rect = Rect2i(rect.position + used.position, used.size)
	var sum := Vector3.ZERO
	var row := 0
	var y := rect.position.y
	while y < rect.end.y:
		var h := mini(cell_px, rect.end.y - y)
		var shift := (cell_px / 2) if row % 2 == 1 else 0
		var x := rect.position.x - shift
		while x < rect.end.x:
			var x0 := maxi(x, rect.position.x)
			var x1 := mini(x + cell_px, rect.end.x)
			if x1 - x0 >= 2:
				var cell := Rect2i(x0, y, x1 - x0, h)
				if img == null or _coverage(img, cell) >= min_cell_coverage:
					var pc := _make_piece(cell)
					_pieces.append(pc)
					sum += pc.target
			x += cell_px
		y += cell_px
		row += 1
	if not _pieces.is_empty():
		_center = sum / float(_pieces.size())
		_center.z = 0.0


func _coverage(img: Image, cell: Rect2i) -> float:
	var solid := 0
	var total := 0
	var step := 2 if cell.size.x * cell.size.y > 64 else 1
	for yy in range(cell.position.y, cell.end.y, step):
		for xx in range(cell.position.x, cell.end.x, step):
			total += 1
			if img.get_pixel(xx, yy).a > 0.4:
				solid += 1
	return float(solid) / float(maxi(total, 1))


func _make_piece(cell: Rect2i) -> Piece:
	var pc := Piece.new()
	var s := Sprite3D.new()
	s.texture = source_texture
	s.region_enabled = true
	s.region_rect = Rect2(cell)
	s.pixel_size = pixel_size
	s.centered = true
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.shaded = false
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.modulate = Color(bark_tint, 0.0)
	s.visible = false
	_holder.add_child(s)
	pc.sprite = s
	var center_px := Vector2(cell.position) + Vector2(cell.size) * 0.5 - Vector2(frame_rect.position)
	pc.target = _px_to_local(center_px)
	s.position = pc.target
	return pc


## Toạ độ px trong khung → toạ độ cục bộ của _holder (gốc = điểm chân + độ cao lơ lửng).
func _px_to_local(px: Vector2) -> Vector3:
	return Vector3((px.x - feet_px.x) * pixel_size, (feet_px.y - px.y) * pixel_size, 0.0)


func _prepare_paths() -> void:
	# Thứ tự ghép: từ dưới lên (chân → thân → đầu → gạc), có nhiễu để không ghép thành từng hàng cứng.
	var order: Array[Piece] = _pieces.duplicate()
	var noise := {}
	for pc in order:
		noise[pc] = pc.target.y + randf_range(-0.9, 0.9)
	order.sort_custom(func(a: Piece, b: Piece) -> bool: return noise[a] < noise[b])
	var span := maxf(_assemble_time - piece_fly_time, 0.05)
	var n := order.size()
	for i in n:
		var pc := order[i]
		var u := float(i) / float(maxi(n - 1, 1))
		pc.delay = span * pow(u, 0.85)
		pc.locked = false
		pc.spin = randf_range(-3.5, 3.5) * PI
		if randf() < ground_rise_ratio:
			# Trồi lên từ mặt đất dưới chân, uốn cong lên chỗ khớp
			pc.start = Vector3(pc.target.x * 0.45 + randf_range(-3.0, 3.0), -float_height - 0.4, randf_range(-1.5, 1.5))
			pc.ctrl = Vector3(lerpf(pc.start.x, pc.target.x, 0.3) + randf_range(-1.8, 1.8),
				lerpf(pc.start.y, pc.target.y, 0.55) + randf_range(0.5, 2.2), randf_range(-1.0, 1.0))
		else:
			# Xoáy vào từ hai bên
			var side := -1.0 if pc.target.x < _center.x else 1.0
			if randf() < 0.25:
				side = -side
			var r := randf_range(swirl_radius.x, swirl_radius.y)
			var ang := randf_range(-0.9, 1.1)
			pc.start = Vector3(side * cos(ang) * r, _center.y + sin(ang) * r * 0.6, randf_range(-3.0, 2.0))
			var mid := (pc.start + pc.target) * 0.5
			var perp := Vector3(-(pc.target.y - pc.start.y), pc.target.x - pc.start.x, 0.0).normalized()
			pc.ctrl = mid + perp * randf_range(1.2, 3.0) * side
		pc.sprite.position = pc.start
		pc.sprite.visible = false


# ============================== Cập nhật ==============================

func _update_assemble() -> void:
	var all_done := true
	for pc in _pieces:
		var u := clampf((_t - pc.delay) / maxf(piece_fly_time, 0.01), 0.0, 1.0)
		if u <= 0.0:
			all_done = false
			pc.sprite.visible = false
			continue
		pc.sprite.visible = true
		var e := 1.0 - pow(1.0 - u, 3.0)
		var a := pc.start.lerp(pc.ctrl, e)
		var b := pc.ctrl.lerp(pc.target, e)
		pc.sprite.position = a.lerp(b, e)
		pc.sprite.rotation = Vector3(0.0, 0.0, pc.spin * pow(1.0 - e, 2.0))
		var sc := lerpf(0.35, 1.0, e) + sin(u * PI) * 0.18
		pc.sprite.scale = Vector3.ONE * sc
		pc.sprite.modulate = Color(bark_tint, minf(1.0, u * 4.0))
		if u >= 1.0:
			if not pc.locked:
				pc.locked = true
				pc.sprite.position = pc.target
				pc.sprite.rotation = Vector3.ZERO
				pc.sprite.scale = Vector3.ONE
				_locked_count += 1
				piece_locked.emit(_locked_count, _pieces.size())
		else:
			all_done = false
	if all_done:
		_mode = Mode.HOLD
		assembled.emit()


func _update_crack() -> void:
	var k := clampf(_t / _crack_time, 0.0, 1.0)
	var amp := lerpf(0.01, 0.11, k * k)
	var glow := 0.5 + 0.5 * sin(_t * lerpf(10.0, 38.0, k))
	for pc in _pieces:
		if pc.falling:
			continue
		pc.sprite.position = pc.target + Vector3(randf_range(-amp, amp), randf_range(-amp, amp), 0.0)
		pc.sprite.rotation = Vector3(0.0, 0.0, randf_range(-amp, amp) * 1.6)
		var lit := bark_tint.lerp(spirit_color, glow * k * 0.55)
		pc.sprite.modulate = Color(lit, 1.0)
		# Vài mảnh vỏ lở ra rơi trước khi vỡ hẳn
		if k > 0.25 and randf() < 0.0035:
			pc.falling = true
			pc.vel = Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.0), randf_range(0.0, 1.0))
			pc.ang_vel = randf_range(-6.0, 6.0)
			pc.life = 1.2
			pc.age = 0.0
	_update_falling(get_process_delta_time())


func _update_falling(delta: float) -> void:
	for pc in _pieces:
		if not pc.falling or not pc.sprite.visible:
			continue
		_step_piece(pc, delta)


func _update_burst(delta: float) -> void:
	var alive := false
	for pc in _pieces:
		if not pc.sprite.visible:
			continue
		_step_piece(pc, delta)
		if pc.sprite.visible:
			alive = true
	if not alive and _t > 0.2:
		_mode = Mode.IDLE
		burst_finished.emit()
		queue_free()


func _step_piece(pc: Piece, delta: float) -> void:
	pc.age += delta
	pc.vel.y -= burst_gravity * delta
	pc.vel *= pow(0.35, delta)
	pc.sprite.position += pc.vel * delta
	pc.sprite.rotation.z += pc.ang_vel * delta
	var fade := clampf((pc.life - pc.age) / maxf(pc.life * 0.4, 0.01), 0.0, 1.0)
	var c := pc.sprite.modulate
	c.a = fade
	pc.sprite.modulate = c
	if pc.age >= pc.life:
		pc.sprite.visible = false


func _face_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _holder == null:
		return
	_holder.global_basis = cam.global_basis.orthonormalized()


# ============================== Quầng sáng ==============================

func _make_glow_quad(size: Vector2, color: Color, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = MaterialBank.shared(&"stag_assembly_glow", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = true
		return m).duplicate()                 # mỗi quầng tự đổi độ mờ
	mat.albedo_texture = _glow_tex
	mat.albedo_color = color
	mat.render_priority = priority
	mi.material_override = mat
	return mi


func _set_quad_alpha(mi: MeshInstance3D, a: float) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var mat := mi.material_override as StandardMaterial3D
	if mat:
		var c := mat.albedo_color
		c.a = a
		mat.albedo_color = c


static func _make_radial_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
