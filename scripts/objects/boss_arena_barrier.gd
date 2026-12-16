class_name BossArenaBarrier
extends Node3D

## Hàng rào rễ cây cổ thụ đan xoắn khóa lối vào phòng Boss (Tổ Ong).
## - Tận dụng cùng phong cách rễ cây + shader xuyên thấu (hive_wall_see_through.gdshader)
##   và texture vỏ cây xoắn (Bark_TwistedTree) để hòa nhập hoàn toàn với hang ong, không bị cảm giác nhựa.
## - Mặc định mở (ẩn + tắt va chạm).
## - seal(): các chùm rễ cổ thụ trồi lên & đan kín lối vào từ sàn và 2 vách hang kèm rung đất + bụi đất/mật.
## - unseal(): rễ cây rung chuyển, nứt vỡ bụi sáng rồi rút xuống mở lại lối ra.

const SHADER_WALL_ST := preload("res://assets/shaders/world/hive_wall_see_through.gdshader")
const BARK_TEX_PATH := "res://assets/nature_pack/Bark_TwistedTree.png"
const CLAY_TEX_PATH := "res://assets/meshes/beehive/tex_hive_clay.png"

@export var barrier_width := 13.5
@export var barrier_height := 6.5
@export var barrier_thickness := 1.6
@export var defeat_flag := "moc.miniboss.defeated"
## Dùng cho đấu trường ngoài trời (Đỉnh Rừng Mộc Linh): mọi cụm rễ mọc cong từ mặt đất (không cụt đầu lơ lửng),
## pháp tuyến hướng ra ngoài đón nắng chuẩn và ánh rêu linh lực xanh lục bảo.
@export var outdoor_forest_style := false

var is_sealed := false

var _body: StaticBody3D
var _col: CollisionShape3D
var _visuals: Node3D
var _root_groups: Array[Node3D] = []
var _tween: Tween


func _ready() -> void:
	_build_collider()
	_build_root_visuals()
	_set_sealed_immediate(false)


func seal(animate := true) -> void:
	if is_sealed:
		return
	if defeat_flag != "" and WorldState.is_set(defeat_flag):
		return
	is_sealed = true
	_set_collision_enabled(true)
	_kill_tween()

	if not animate:
		_set_sealed_immediate(true)
		return

	_visuals.visible = true
	AudioManager.play_at(&"MOC-04", global_position)
	ScreenFX.shake(9.5)
	ScreenFX.rumble(5.5, 0.7)
	_spawn_barrier_fx(true)

	# Từng chùm rễ (trái, phải, giữa) mọc trồi & vươn ngang đan chéo vào nhau với độ trễ nhẹ cho tự nhiên
	_tween = create_tween().set_parallel(true)
	for i in _root_groups.size():
		var g := _root_groups[i]
		var target_pos: Vector3 = g.get_meta(&"open_pos", Vector3.ZERO)
		var start_offset: Vector3 = g.get_meta(&"hide_offset", Vector3(0.0, -barrier_height, 0.0))
		g.position = target_pos + start_offset
		g.scale = Vector3(0.85, 0.25, 0.85)
		var delay := float(i) * 0.08
		_tween.tween_property(g, "position", target_pos, 0.65).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(g, "scale", Vector3.ONE, 0.58).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _tween.finished


func unseal(animate := true) -> void:
	if not is_sealed:
		return
	is_sealed = false
	_set_collision_enabled(false)
	_kill_tween()

	if not animate:
		_set_sealed_immediate(false)
		return

	AudioManager.play_at(&"MOC-04", global_position)
	ScreenFX.shake(6.5)
	_spawn_barrier_fx(false)

	_tween = create_tween().set_parallel(true)
	for i in _root_groups.size():
		var g := _root_groups[i]
		var target_pos: Vector3 = g.get_meta(&"open_pos", Vector3.ZERO)
		var hide_offset: Vector3 = g.get_meta(&"hide_offset", Vector3(0.0, -barrier_height, 0.0))
		var delay := float(i) * 0.06
		_tween.tween_property(g, "position", target_pos + hide_offset, 0.85).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(g, "scale", Vector3(0.75, 0.12, 0.75), 0.85).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _tween.finished

	if is_instance_valid(_visuals):
		_visuals.visible = false


func _set_sealed_immediate(on: bool) -> void:
	is_sealed = on
	_set_collision_enabled(on)
	if _visuals:
		_visuals.visible = on
		for g in _root_groups:
			var target_pos: Vector3 = g.get_meta(&"open_pos", Vector3.ZERO)
			var hide_offset: Vector3 = g.get_meta(&"hide_offset", Vector3(0.0, -barrier_height, 0.0))
			g.position = target_pos if on else (target_pos + hide_offset)
			g.scale = Vector3.ONE


func _set_collision_enabled(on: bool) -> void:
	if _body:
		_body.collision_layer = 1 if on else 0
	if _col:
		_col.set_deferred("disabled", not on)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null


func _spawn_barrier_fx(is_sealing: bool) -> void:
	var host: Node = get_parent() if get_parent() else self
	var dust_col := Color(0.78, 0.56, 0.28) if is_sealing else Color(0.95, 0.78, 0.42)
	var half := barrier_width * 0.44
	for frac: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var p: Vector3 = global_position + global_basis.x * (frac * half) + Vector3.UP * 0.2
		QueenFx.ground(host, &"fx_shockwave", p, 2.2 if is_sealing else 2.6, 0.0, 0.25)
		QueenFx.burst(host, &"p_ember", p + Vector3.UP * 0.9, 10, 3.0, 1.1, 1.2, 1.35, dust_col, 45.0, Vector3.UP, false, 1.1)


func _build_collider() -> void:
	_body = StaticBody3D.new()
	_body.name = "BarrierCollider"
	_body.collision_layer = 0
	_body.collision_mask = 0
	add_child(_body)

	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(barrier_width, barrier_height + 2.5, barrier_thickness)
	_col.shape = box
	_col.position = Vector3(0.0, (barrier_height + 2.5) * 0.5, 0.0)
	_col.disabled = true
	_body.add_child(_col)


# =================== Dựng rễ cây cổ thụ đan xoắn (SurfaceTool) ===================

func _build_root_visuals() -> void:
	_visuals = Node3D.new()
	_visuals.name = "RootVisuals"
	add_child(_visuals)
	_root_groups.clear()

	var bark_tex: Texture2D = load(BARK_TEX_PATH) as Texture2D
	if bark_tex == null:
		bark_tex = load(CLAY_TEX_PATH) as Texture2D

	if outdoor_forest_style:
		_build_outdoor_forest_roots(bark_tex)
		return

	var root_mat := _make_root_material(bark_tex, Color(0.48, 0.32, 0.20, 1.0), 0.94)
	var dark_root_mat := _make_root_material(bark_tex, Color(0.36, 0.23, 0.15, 1.0), 0.96)

	var hw := barrier_width * 0.52
	var h := barrier_height

	# Nhóm 1: Cụm rễ lớn mọc trồi lên từ nền sàn & đan chéo chính giữa
	var floor_curves: Array = [
		[_sample_curve(Vector3(-hw * 0.65, -0.4, 0.25), Vector3(-hw * 0.20, h * 0.45, -0.30), Vector3(hw * 0.38, h * 0.96, 0.20), 10, 0.22, 1.0), 0.64, 0.22],
		[_sample_curve(Vector3(hw * 0.62, -0.4, -0.22), Vector3(hw * 0.16, h * 0.48, 0.32), Vector3(-hw * 0.42, h * 0.94, -0.18), 10, 0.22, 2.5), 0.62, 0.20],
		[_sample_curve(Vector3(-hw * 0.28, -0.4, -0.35), Vector3(0.15, h * 0.42, 0.28), Vector3(-0.35, h * 1.02, -0.12), 10, 0.26, 4.1), 0.58, 0.18],
		[_sample_curve(Vector3(hw * 0.24, -0.4, 0.34), Vector3(-0.25, h * 0.38, -0.26), Vector3(hw * 0.48, h * 0.88, 0.15), 10, 0.24, 5.7), 0.54, 0.18],
		[_sample_curve(Vector3(-hw * 0.85, -0.4, -0.10), Vector3(-hw * 0.55, h * 0.52, 0.35), Vector3(-hw * 0.18, h * 0.92, -0.15), 9, 0.20, 7.2), 0.56, 0.20],
		[_sample_curve(Vector3(hw * 0.84, -0.4, 0.12), Vector3(hw * 0.52, h * 0.50, -0.34), Vector3(hw * 0.16, h * 0.90, 0.18), 9, 0.20, 8.9), 0.56, 0.20],
	]
	_add_root_group("CenterRoots", floor_curves, root_mat, Vector3.ZERO, Vector3(0.0, -h * 0.95, 0.0))

	# Nhóm 2: Cụm rễ ngang vươn từ vách Tây sang đan kín khoảng trống
	var west_curves: Array = [
		[_sample_curve(Vector3(-hw * 1.08, h * 0.22, 0.30), Vector3(-hw * 0.25, h * 0.34, -0.32), Vector3(hw * 0.55, h * 0.18, 0.22), 10, 0.20, 10.3), 0.52, 0.20],
		[_sample_curve(Vector3(-hw * 1.08, h * 0.56, -0.26), Vector3(-hw * 0.15, h * 0.68, 0.34), Vector3(hw * 0.72, h * 0.48, -0.18), 10, 0.24, 12.1), 0.48, 0.18],
		[_sample_curve(Vector3(-hw * 1.05, h * 0.84, 0.18), Vector3(-hw * 0.30, h * 0.64, -0.28), Vector3(hw * 0.42, h * 0.78, 0.26), 9, 0.18, 13.7), 0.42, 0.16],
		[_sample_curve(Vector3(-hw * 1.02, h * 0.12, -0.42), Vector3(-hw * 0.40, h * 0.24, 0.18), Vector3(hw * 0.25, h * 0.08, -0.20), 9, 0.16, 15.2), 0.38, 0.14],
	]
	_add_root_group("WestRoots", west_curves, dark_root_mat, Vector3.ZERO, Vector3(-barrier_width * 0.45, -h * 0.35, 0.0))

	# Nhóm 3: Cụm rễ ngang vươn từ vách Đông sang khóa chặt lưới rễ
	var east_curves: Array = [
		[_sample_curve(Vector3(hw * 1.08, h * 0.26, -0.32), Vector3(hw * 0.22, h * 0.42, 0.32), Vector3(-hw * 0.58, h * 0.22, -0.24), 10, 0.22, 17.4), 0.52, 0.20],
		[_sample_curve(Vector3(hw * 1.08, h * 0.62, 0.28), Vector3(hw * 0.12, h * 0.52, -0.34), Vector3(-hw * 0.70, h * 0.60, 0.20), 10, 0.24, 19.0), 0.46, 0.18],
		[_sample_curve(Vector3(hw * 1.04, h * 0.88, -0.16), Vector3(hw * 0.26, h * 0.72, 0.30), Vector3(-hw * 0.40, h * 0.82, -0.22), 9, 0.18, 20.8), 0.40, 0.15],
		[_sample_curve(Vector3(hw * 1.02, h * 0.14, 0.40), Vector3(hw * 0.35, h * 0.26, -0.20), Vector3(-hw * 0.28, h * 0.10, 0.22), 9, 0.16, 22.3), 0.36, 0.14],
	]
	_add_root_group("EastRoots", east_curves, dark_root_mat, Vector3.ZERO, Vector3(barrier_width * 0.45, -h * 0.35, 0.0))


func _build_outdoor_forest_roots(bark_tex: Texture2D) -> void:
	var bark_light := _make_outdoor_bark_material(bark_tex, Color(0.88, 0.76, 0.56, 1.0), Color(0.14, 0.38, 0.20), 0.32)
	var bark_moss := _make_outdoor_bark_material(bark_tex, Color(0.62, 0.68, 0.44, 1.0), Color(0.18, 0.52, 0.26), 0.42)

	var hw := barrier_width * 0.48
	var h := barrier_height * 0.88

	# Cụm giữa: các vòm rễ cổ thụ mọc từ nền đá vươn chéo đan vào nhau, ngọn thuôn nhọn tự nhiên
	var center_curves: Array = [
		[_sample_curve(Vector3(-hw * 0.42, -0.55, 0.24), Vector3(-hw * 0.08, h * 0.58, -0.26), Vector3(hw * 0.28, h * 0.96, 0.14), 11, 0.22, 1.1), 0.58, 0.09],
		[_sample_curve(Vector3(hw * 0.40, -0.55, -0.22), Vector3(hw * 0.06, h * 0.62, 0.28), Vector3(-hw * 0.30, h * 0.94, -0.14), 11, 0.22, 2.7), 0.56, 0.09],
		[_sample_curve(Vector3(-hw * 0.12, -0.55, -0.30), Vector3(hw * 0.14, h * 0.52, 0.22), Vector3(-hw * 0.06, h * 1.04, -0.08), 11, 0.24, 4.3), 0.54, 0.08],
		[_sample_curve(Vector3(hw * 0.16, -0.55, 0.28), Vector3(-hw * 0.18, h * 0.46, -0.24), Vector3(hw * 0.08, h * 0.98, 0.10), 11, 0.24, 5.9), 0.52, 0.08],
		[_sample_curve(Vector3(-hw * 0.52, -0.55, -0.18), Vector3(0.0, h * 0.44, 0.26), Vector3(hw * 0.52, -0.55, -0.18), 12, 0.18, 7.1), 0.46, 0.42],
	]
	_add_root_group("CenterRoots", center_curves, bark_light, Vector3.ZERO, Vector3(0.0, -h * 1.05, 0.0), true)

	# Cụm cánh trái (từ nền đất bên trái vươn vòm vào giữa, không có đầu cắt lơ lửng)
	var left_curves: Array = [
		[_sample_curve(Vector3(-hw * 0.96, -0.55, 0.18), Vector3(-hw * 0.68, h * 0.54, -0.24), Vector3(-hw * 0.32, h * 0.84, 0.16), 10, 0.20, 9.2), 0.52, 0.08],
		[_sample_curve(Vector3(-hw * 0.78, -0.55, -0.22), Vector3(-hw * 0.48, h * 0.48, 0.26), Vector3(-hw * 0.14, h * 0.78, -0.12), 10, 0.20, 11.4), 0.48, 0.08],
		[_sample_curve(Vector3(-hw * 1.02, -0.55, -0.10), Vector3(-hw * 0.82, h * 0.36, 0.22), Vector3(-hw * 0.56, h * 0.68, -0.16), 9, 0.18, 13.6), 0.44, 0.07],
		[_sample_curve(Vector3(-hw * 0.92, -0.55, 0.26), Vector3(-hw * 0.50, h * 0.32, -0.20), Vector3(-hw * 0.08, -0.55, 0.20), 11, 0.16, 15.1), 0.40, 0.36],
	]
	_add_root_group("WestRoots", left_curves, bark_moss, Vector3.ZERO, Vector3(0.0, -h * 1.0, 0.0), true)

	# Cụm cánh phải (từ nền đất bên phải vươn vòm đối xứng)
	var right_curves: Array = [
		[_sample_curve(Vector3(hw * 0.96, -0.55, -0.18), Vector3(hw * 0.68, h * 0.56, 0.24), Vector3(hw * 0.30, h * 0.86, -0.16), 10, 0.20, 17.3), 0.52, 0.08],
		[_sample_curve(Vector3(hw * 0.78, -0.55, 0.22), Vector3(hw * 0.48, h * 0.48, -0.26), Vector3(hw * 0.12, h * 0.76, 0.12), 10, 0.20, 19.5), 0.48, 0.08],
		[_sample_curve(Vector3(hw * 1.02, -0.55, 0.10), Vector3(hw * 0.82, h * 0.38, -0.22), Vector3(hw * 0.54, h * 0.70, 0.16), 9, 0.18, 21.7), 0.44, 0.07],
		[_sample_curve(Vector3(hw * 0.92, -0.55, -0.26), Vector3(hw * 0.50, h * 0.34, 0.20), Vector3(hw * 0.08, -0.55, -0.20), 11, 0.16, 23.2), 0.40, 0.36],
	]
	_add_root_group("EastRoots", right_curves, bark_moss, Vector3.ZERO, Vector3(0.0, -h * 1.0, 0.0), true)


func _make_outdoor_bark_material(tex: Texture2D, tint: Color, glow: Color, glow_energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = glow_energy
	return mat


func _add_root_group(group_name: String, curves: Array, mat: Material, open_pos: Vector3, hide_offset: Vector3, flip_winding: bool = false) -> void:
	var holder := Node3D.new()
	holder.name = group_name
	holder.set_meta(&"open_pos", open_pos)
	holder.set_meta(&"hide_offset", hide_offset)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry in curves:
		var pts: Array = entry[0]
		var r0: float = entry[1]
		var r1: float = entry[2]
		_emit_root_tube(st, pts, r0, r1, flip_winding)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(mi)

	_visuals.add_child(holder)
	_root_groups.append(holder)


func _make_root_material(tex: Texture2D, tint: Color, roughness: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_WALL_ST
	mat.set_shader_parameter(&"albedo_texture", tex)
	mat.set_shader_parameter(&"albedo_color", tint)
	mat.set_shader_parameter(&"use_vertex_color", true)
	mat.set_shader_parameter(&"roughness_val", roughness)
	mat.set_shader_parameter(&"enable_see_through", false)
	return mat


## Lấy mẫu đường cong Bezier bậc 2 kèm độ uốn lượn hữu cơ để rễ cây tự nhiên, không thẳng đơ.
func _sample_curve(p0: Vector3, p1: Vector3, p2: Vector3, steps: int, wobble: float, seed: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var p := omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2
		var env := sin(t * PI)
		p.x += sin(t * TAU * 1.5 + seed) * wobble * env
		p.y += cos(t * TAU * 1.2 + seed * 1.7) * wobble * 0.7 * env
		p.z += sin(t * TAU * 1.8 + seed * 2.3) * wobble * 1.2 * env
		pts.append(p)
	return pts


## Sinh ống rễ sần sùi (cùng kỹ thuật _emit_root_tube trong build_beehive_interior.gd, thêm mấu sần tự nhiên).
func _emit_root_tube(st: SurfaceTool, pts: Array, r0: float, r1: float, flip_winding: bool = false) -> void:
	var segs := 8
	var rings: Array = []
	var cum_len := 0.0
	var lens: Array[float] = [0.0]
	for i in range(1, pts.size()):
		cum_len += (pts[i] as Vector3).distance_to(pts[i - 1] as Vector3)
		lens.append(cum_len)

	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var tang: Vector3
		if i == 0:
			tang = ((pts[1] as Vector3) - p).normalized()
		elif i == pts.size() - 1:
			tang = (p - (pts[i - 1] as Vector3)).normalized()
		else:
			tang = ((pts[i + 1] as Vector3) - (pts[i - 1] as Vector3)).normalized()
		var up_ref := Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT
		var right := tang.cross(up_ref).normalized()
		var up := right.cross(tang).normalized()
		var t := float(i) / float(maxi(pts.size() - 1, 1))
		var base_r := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for s in range(segs):
			var ang := float(s) / float(segs) * TAU + t * 2.4
			# Độ gồ ghề nhẹ quanh tiết diện để rễ có gân xoắn, không tròn trơn như ống nhựa
			var ridge := 1.0 + 0.16 * sin(ang * 3.0 + t * 5.0) + 0.08 * cos(t * 11.0 + float(s))
			var rad := base_r * ridge
			ring.append(p + (right * cos(ang) + up * sin(ang)) * rad)
		rings.append(ring)

	for i in range(pts.size() - 1):
		var r_a: Array = rings[i]
		var r_b: Array = rings[i + 1]
		var v_a: float = lens[i] * 0.45
		var v_b: float = lens[i + 1] * 0.45
		# Gốc rễ sẫm hơn phần ngọn để có chiều sâu thị giác
		var shade_a := lerpf(0.62, 1.0, float(i) / float(pts.size() - 1))
		var shade_b := lerpf(0.62, 1.0, float(i + 1) / float(pts.size() - 1))
		var col_a := Color(shade_a, shade_a * 0.95, shade_a * 0.9)
		var col_b := Color(shade_b, shade_b * 0.95, shade_b * 0.9)
		for s in range(segs):
			var sn := (s + 1) % segs
			var u0 := float(s) / float(segs) * 2.0
			var u1 := float(s + 1) / float(segs) * 2.0
			var p00: Vector3 = r_a[s]
			var p10: Vector3 = r_a[sn]
			var p01: Vector3 = r_b[s]
			var p11: Vector3 = r_b[sn]
			if flip_winding:
				_tri(st, p00, p11, p01, Vector2(u0, v_a), Vector2(u1, v_b), Vector2(u0, v_b), col_a, col_b, col_b)
				_tri(st, p00, p10, p11, Vector2(u0, v_a), Vector2(u1, v_a), Vector2(u1, v_b), col_a, col_a, col_b)
			else:
				_tri(st, p00, p01, p11, Vector2(u0, v_a), Vector2(u0, v_b), Vector2(u1, v_b), col_a, col_b, col_b)
				_tri(st, p00, p11, p10, Vector2(u0, v_a), Vector2(u1, v_b), Vector2(u1, v_a), col_a, col_b, col_a)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.add_vertex(c)
