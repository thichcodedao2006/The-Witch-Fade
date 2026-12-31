class_name StagSunUltSkill
extends WoodStagSkillBase

## GĐ3 · Thái Dương Hắc Tinh (chiêu cuối, sunUlt của artifact): boss gồng (enrage), một mặt trời đen (ART-SUN)
## bám đỉnh đầu phình từ sun_sc_from → sun_sc_to trong sun_charge giây; màn hình ám tím nhấp nháy đậm dần.
## Cùng lúc bush_count bụi dây leo (ART-BUSH, sống bush_life giây) mọc quanh boss: góc = hướng tới người chơi
## + (i − 1) × bush_spread (+ lệch ngẫu nhiên bush_jitter), cách boss bush_dist_min…bush_dist_max m.
## Sau mỗi bụi là một "bóng râm" dán đất (hình thang từ mép bụi kéo xa shadow_len m khỏi boss, nền tối viền
## nét đứt ngọc bích) chỉ chỗ núp. Hết giờ: rung mạnh, người chơi được an toàn nếu có bụi nằm giữa (gần boss
## hơn người chơi và đoạn boss → người chơi đi qua bán kính bush_radius của bụi); không thì nhận power của
## tres + statuses (Độc). Rồi chớp sáng tím nhạt flash_time giây. Khoảng cách theo mét artifact (_m()).

@export var sun_charge := 3.2
## ART-SUN vẽ ở sc 1, nửa độ phân giải (px × 2).
@export var sun_sc_from := 0.5
@export var sun_sc_to := 2.1
@export var cast_shake := 3.0
@export var fire_shake := 9.0
@export var bush_count := 3
@export var bush_spread := 2.1
@export var bush_jitter := 0.4
@export var bush_dist_min := 2.8
@export var bush_dist_max := 3.6
@export var bush_radius := 0.9
@export var bush_life := 8.0
## ART-BUSH vẽ đúng cỡ rootWall sc .85 của artifact.
@export var bush_scale := 1.0
@export var shadow_len := 14.0
@export var shadow_color := Color(0.047, 0.133, 0.098, 0.75)
@export var shadow_rim_color := Color(0.239, 0.859, 0.69, 0.9)
## Màn ám tím (GEM[1]) độ đục tint_from → tint_from + tint_add, nhấp nháy 12 rad/s.
@export var tint_color := Color("#B34BFF")
@export var tint_from := 0.08
@export var tint_add := 0.14
@export var flash_color := Color("#E0B5FF")
@export var flash_strength := 0.85
@export var flash_time := 0.5
@export var statuses: Array[StatusData] = []
@export var after_wait := 1.0

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("enrage")
	_shake(cast_shake)
	var center := _ground(s.global_position)
	var sun := _fx_follow_point("ART-SUN", &"crown", sun_sc_from * 2.0, sun_charge + 0.2)
	if sun:
		sun.no_depth_test = true
		sun.render_priority = 1
	# bụi dây leo + bóng râm
	var aim := _dir_to(_target_pos())
	var bushes: Array[Vector3] = []
	for i in bush_count:
		var a := (i - (bush_count - 1) * 0.5) * bush_spread + randf() * bush_jitter
		var r := randf_range(bush_dist_min, bush_dist_max)
		var pos := center + _rot(aim, a) * _m(r)
		bushes.append(pos)
		_bush(pos)
		var sh := _shadow(center, pos)
		if sh:
			_spawned.append(sh)
	var tint := _tint_layer()
	var t := 0.0
	while t < sun_charge:
		await get_tree().physics_frame
		if not _ok():
			return
		t += get_physics_process_delta_time()
		var k := minf(t / sun_charge, 1.0)
		if is_instance_valid(sun):
			sun.pixel_size = _px(lerpf(sun_sc_from, sun_sc_to, k) * 2.0)
		if is_instance_valid(tint):
			tint.color.a = tint_from + tint_add * k * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012))
	_cleanup()
	_shake(fire_shake)
	ScreenFX.flash(flash_strength, flash_time, flash_color)
	var p := _target_node()
	if p and not _is_safe(center, p.global_position, bushes):
		_blast(_ground(p.global_position), _m(0.4), data.get_power(_level), 0.0, statuses)
	await _wait(after_wait)

## Có bụi nào che người chơi khỏi boss không (artifact: dd(bụi, boss) < dd(người, boss) và segD < r).
func _is_safe(center: Vector3, player: Vector3, bushes: Array[Vector3]) -> bool:
	var c := Vector2(center.x, center.z)
	var pl := Vector2(player.x, player.z)
	for b in bushes:
		var bp := Vector2(b.x, b.z)
		if bp.distance_to(c) >= pl.distance_to(c):
			continue
		if Geometry2D.get_closest_point_to_segment(bp, c, pl).distance_to(bp) < _m(bush_radius):
			return true
	return false

## Bụi dây leo: mọc (play) → lắc (loop) → sau bush_life giây thu lại (end) rồi tự hủy. Sống độc lập với chiêu.
func _bush(pos: Vector3) -> void:
	var spr := StagFx.make("ART-BUSH", 2, _px(bush_scale))
	if spr == null:
		return
	world().add_child(spr)
	spr.global_position = _ground(pos)
	spr.flip_h = randf() < 0.5
	spr.play(&"play")
	spr.animation_finished.connect(func() -> void:
		if spr.animation == &"play":
			spr.play(&"loop")
		elif spr.animation == &"end":
			spr.queue_free())
	get_tree().create_timer(bush_life, false).timeout.connect(func() -> void:
		if is_instance_valid(spr):
			spr.play(&"end"))

## Bóng râm sau bụi: hình thang dán đất (nền tối + viền nét đứt), như artifact vẽ trong lúc tụ.
func _shadow(center: Vector3, bush: Vector3) -> MeshInstance3D:
	var c := Vector2(center.x, center.z)
	var b := Vector2(bush.x, bush.z)
	var d := b.distance_to(c)
	if d < 0.01:
		return null
	var br := _m(bush_radius)
	var a := (b - c).angle()
	var w := asin(minf(0.99, br / d))
	var far := _m(shadow_len)
	var pts := PackedVector2Array([
		b + Vector2.from_angle(a + PI * 0.5) * br,
		c + Vector2.from_angle(a + w) * far,
		c + Vector2.from_angle(a - w) * far,
		b + Vector2.from_angle(a - PI * 0.5) * br])
	var y := s.global_position.y + 0.025
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[0, 1, 2], [0, 2, 3]]:
		for i in tri:
			im.surface_set_color(shadow_color)
			im.surface_add_vertex(Vector3(pts[i].x, y, pts[i].y))
	# viền nét đứt (artifact: dash 6 / gap 4 px, nét 2 px; 60 px = 1 m)
	var dash := _m(0.1)
	var gap := _m(0.0667)
	var half := _m(0.0167)
	for e in 4:
		var p0 := pts[e]
		var p1 := pts[(e + 1) % 4]
		var L := p0.distance_to(p1)
		var dv := (p1 - p0) / maxf(L, 0.001)
		var n := Vector2(-dv.y, dv.x) * half
		var u := 0.0
		while u < L:
			var q0 := p0 + dv * u
			var q1 := p0 + dv * minf(u + dash, L)
			var quad := [q0 + n, q1 + n, q1 - n, q0 - n]
			for i in [0, 1, 2, 0, 2, 3]:
				im.surface_set_color(shadow_rim_color)
				im.surface_add_vertex(Vector3(quad[i].x, y + 0.002, quad[i].y))
			u += dash + gap
	im.surface_end()
	var mat := MaterialBank.shared(&"stag_sun_rim", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world().add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	return mi

## Lớp ám tím toàn màn hình (dọn khi chiêu kết thúc / bị hủy).
func _tint_layer() -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = 2
	var rect := ColorRect.new()
	rect.color = Color(tint_color, tint_from)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	world().add_child(layer)
	_spawned.append(layer)
	return rect
