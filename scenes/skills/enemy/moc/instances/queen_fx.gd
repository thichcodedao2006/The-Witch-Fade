class_name QueenFx
extends RefCounted

## VFX Ong chúa v2.3 dựng từ sprite của artifact (assets/monsters/moc/queen_bee/vfx/v23,
## SpriteFrames sinh từ vfx_manifest.json: tên animation = tên asset).
## - 24 px = 1 m (preview_px_per_m của manifest).
## - Hình "trên đất" vẽ sẵn elip 2:1 → đặt nằm phẳng và kéo ×2 theo trục sâu cho thành vòng tròn thật;
##   camera nghiêng tự làm nó dẹt lại đúng như bản vẽ.

const FRAMES: SpriteFrames = preload("res://assets/monsters/moc/queen_bee/vfx/v23/qbee_v23_frames.tres")
const PX := 1.0 / 24.0
const GROUND_LIFT := 0.04
## Asset vẽ hoà màu cộng (blend "add" trong manifest).
const ADD_ANIMS := [&"p_spark_streak", &"p_ember", &"p_glow_soft", &"p_glow_ground", &"fx_honey_pillar"]

## Lệch tâm (px) để điểm anchor của manifest trùng gốc node.
const OFFSETS := {
	&"p_spark_streak": Vector2(-7, 0), &"p_droplet_honey": Vector2(0, 2), &"p_droplet_poison": Vector2(0, 2),
	&"fx_droplet_splat_honey": Vector2(0, 1), &"fx_droplet_splat_poison": Vector2(0, 1),
	&"fx_muzzle_honey": Vector2(10, 0), &"fx_muzzle_poison": Vector2(10, 0),
	&"fx_telegraph_line_tile": Vector2(16, 0), &"fx_formation_tile": Vector2(8, 0),
	&"fx_net_ring_dash": Vector2(8, 0),
	&"spr_spike_honey": Vector2(-8, 0), &"spr_spike_poison": Vector2(-8, 0),
	&"spr_spike_poison_big": Vector2(-12, 0), &"spr_spike_pierce": Vector2(-18, 0),
	&"fx_spike_stuck_honey": Vector2(2, 5), &"fx_spike_stuck_poison": Vector2(2, 5),
	&"spr_spike_rain": Vector2(0, -18), &"spr_spike_stake": Vector2(0, 18),
	&"fx_meteor_tail": Vector2(28, 0), &"fx_ground_fire": Vector2(0, 10),
	&"fx_honey_pillar": Vector2(0, 128),
	&"fx_phase2_aura_back": Vector2(0, 40), &"fx_phase2_aura_front": Vector2(0, 40),
}
## Bán kính (px, theo trục ngang) của hình tròn trên đất ở scale 1, để scale theo bán kính đòn (m).
const GROUND_RADIUS_PX := {
	&"fx_shockwave": 44.0, &"fx_telegraph_circle": 64.0, &"fx_royal_telegraph": 64.0,
	&"fx_punish_ring": 48.0, &"fx_poison_pool": 80.0, &"fx_honey_puddle": 32.0,
	&"fx_hex_summon": 88.0, &"fx_crater": 32.0, &"fx_scorch": 32.0, &"fx_poison_wake": 16.0,
	&"p_glow_ground": 32.0, &"fx_crack": 32.0,
}

## Tên màu (honey / poison / red / orange / white / green) gần nhất với màu vạch báo.
static func color_kind(c: Color) -> StringName:
	var table := {
		&"honey": Color(0.96, 0.70, 0.0), &"poison": Color(0.65, 0.3, 1.0), &"red": Color(1.0, 0.16, 0.16),
		&"orange": Color(1.0, 0.48, 0.24), &"white": Color(1.0, 0.95, 0.84), &"green": Color(0.48, 0.85, 0.56),
	}
	var best := &"honey"
	var best_d := INF
	for k in table:
		var t: Color = table[k]
		var d := Vector3(c.r - t.r, c.g - t.g, c.b - t.b).length_squared()
		if d < best_d:
			best_d = d
			best = k
	return best

## Tạo sprite (chưa add). ground: nằm phẳng trên đất; billboard: luôn quay về camera.
static func make(anim: StringName, ground := false, billboard := true) -> AnimatedSprite3D:
	var s := AnimatedSprite3D.new()
	s.sprite_frames = FRAMES
	s.animation = anim
	s.pixel_size = PX
	s.offset = OFFSETS.get(anim, Vector2.ZERO)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ground:
		s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		s.sorting_offset = -1.0
		s.no_depth_test = false
	else:
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
		s.sorting_offset = 1.0
	return s

## Đặt sprite nằm phẳng tại pos (mặt đất), bán kính radius_m (0 = giữ kích thước gốc), quay yaw.
static func lay_flat(s: Node3D, pos: Vector3, radius_m := 0.0, base := &"", yaw := 0.0) -> void:
	var k := 1.0
	if radius_m > 0.0 and GROUND_RADIUS_PX.has(base):
		k = radius_m / (GROUND_RADIUS_PX[base] * PX)
	s.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(k, k * 2.0, k))
	s.global_position = pos + Vector3.UP * GROUND_LIFT

## Phát 1 lần rồi tự hủy. Hình đứng (billboard) tại pos.
static func once(parent: Node, anim: StringName, pos: Vector3, size := 1.0, tint := Color.WHITE) -> AnimatedSprite3D:
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var s := make(anim)
	s.modulate = tint
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * size
	s.play(anim)
	if FRAMES.get_animation_loop(anim):
		fade_out(s, 0.6, 0.3)
	else:
		s.animation_finished.connect(s.queue_free)
	return s

## Hình đứng (billboard) sống life giây rồi mờ dần (anim lặp: lửa, sao…).
static func stand(parent: Node, anim: StringName, pos: Vector3, life: float, size := 1.0) -> AnimatedSprite3D:
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var s := make(anim)
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * size
	s.play(anim)
	fade_out(s, life, 0.4)
	return s

## Hình trên đất: phát anim; life > 0 thì sống life giây (anim lặp), mờ dần fade giây cuối rồi hủy;
## life <= 0 thì hủy khi anim (không lặp) chạy xong.
static func ground(parent: Node, anim: StringName, pos: Vector3, radius_m := 0.0, life := 0.0,
		fade := 0.3, base := &"", yaw := 0.0) -> AnimatedSprite3D:
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var s := make(anim, true)
	parent.add_child(s)
	lay_flat(s, pos, radius_m, base if base != &"" else _base_of(anim), yaw)
	s.play(anim)
	if life > 0.0:
		fade_out(s, life, fade)
	else:
		s.animation_finished.connect(s.queue_free)
	return s

## Sóng vòng trên đất (fx_shockwave_<kind>) nở tới bán kính radius_m.
static func shockwave(parent: Node, pos: Vector3, radius_m: float, kind: StringName) -> void:
	ground(parent, StringName("fx_shockwave_" + str(kind)), pos, radius_m, 0.0, 0.0, &"fx_shockwave")

## Sống life giây rồi mờ dần fade giây cuối, sau đó hủy.
static func fade_out(n: Node, life: float, fade := 0.3) -> void:
	var tw := n.create_tween()
	tw.tween_interval(maxf(life - fade, 0.0))
	tw.tween_property(n, "modulate:a", 0.0, maxf(fade, 0.01))
	tw.tween_callback(n.queue_free)

## Tụ sáng (fx_charge_glow_<kind>) kéo dài đúng duration giây, bám theo parent ở độ cao height.
static func charge(parent: Node3D, height: float, kind: StringName, duration: float, size := 1.0) -> AnimatedSprite3D:
	var anim := StringName("fx_charge_glow_" + str(kind))
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var s := make(anim)
	s.position = Vector3.UP * height
	s.scale = Vector3.ONE * size
	parent.add_child(s)
	s.speed_scale = Vfx.anim_length(FRAMES, anim) / maxf(duration, 0.05)
	s.play(anim)
	s.animation_finished.connect(s.queue_free)
	return s

## Lửa nòng hướng theo dir trên màn hình.
static func muzzle(parent: Node, pos: Vector3, dir: Vector3, kind: StringName, size := 1.0) -> void:
	var anim := StringName("fx_muzzle_" + str(kind))
	if parent == null or not FRAMES.has_animation(anim):
		return
	var s := make(anim, false, false)
	parent.add_child(s)
	s.global_position = pos
	Orient.face_screen(s, pos, dir, 0.3, false, Vector3.ONE * size)
	s.play(anim)
	s.animation_finished.connect(s.queue_free)

## Đổi sprite của QueenVenomPuddle (chưa add) sang vũng artifact (fx_poison_pool / fx_honey_puddle):
## nằm phẳng trên đất, bán kính radius_m; anim <base>_start → <base>_loop, hết giờ mờ dần.
static func use_pool_sprite(e: Node, base: StringName, radius_m: float) -> void:
	var spr := e.get(&"sprite") as AnimatedSprite3D
	if spr == null:
		return
	spr.sprite_frames = FRAMES
	spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	spr.axis = Vector3.AXIS_Y
	spr.pixel_size = PX
	spr.offset = Vector2.ZERO
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	spr.sorting_offset = -1.0
	var k: float = radius_m / (GROUND_RADIUS_PX[base] * PX)
	spr.transform = Transform3D(Basis.from_scale(Vector3(k, 1.0, k * 2.0)), Vector3.UP * GROUND_LIFT)
	e.set(&"custom_sprite_layout", true)
	e.set(&"anim_start", StringName(str(base) + "_start"))
	e.set(&"anim_loop", StringName(str(base) + "_loop"))
	e.set(&"anim_end", &"")
	e.set(&"vfx_frames", null)

# =================== Hạt (CPUParticles3D) ===================

## Lưới hạt, dải màu, đường phóng to của các chùm giống nhau: dùng chung, không tạo lại mỗi lần bắn. Không sửa trực tiếp.
static var _parts := {}

static func _part(key: Array, make_it: Callable) -> Resource:
	if not _parts.has(key):
		_parts[key] = make_it.call()
	return _parts[key]

## Chùm hạt dùng sheet artifact (p_*): mỗi hạt lấy 1 frame ngẫu nhiên (biến thể) hoặc chạy hết anim
## trong đời hạt (animate). emit_time > 0: phun liên tục trong emit_time giây thay vì 1 phát.
## emit_time < 0: phun mãi tới khi bị free / tắt emitting. Hạt luôn mờ dần cuối đời; grow > 1: phóng to theo tuổi (khói).
static func burst(parent: Node, anim: StringName, pos: Vector3, amount: int, speed: float, life: float,
		gravity := -9.8, size := 1.0, tint := Color.WHITE, spread := 70.0, dir := Vector3.UP,
		animate := false, grow := 1.0, emit_time := 0.0) -> CPUParticles3D:
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var p := new_burst(anim, amount, speed, life, gravity, size, tint, spread, dir, animate, grow, emit_time)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	if emit_time > 0.0:
		# weakref: hạt có thể bị hủy theo node cha (vd. quả bom) trước khi hết giờ.
		var ref: WeakRef = weakref(p)
		p.get_tree().create_timer(emit_time, false).timeout.connect(func() -> void:
			var pp := ref.get_ref() as CPUParticles3D
			if pp:
				pp.emitting = false
				pp.get_tree().create_timer(life + 0.1, false).timeout.connect(pp.queue_free))
	elif emit_time == 0.0:
		p.finished.connect(p.queue_free)
	return p

## Chùm hạt như burst() nhưng chưa thêm vào cảnh, không tự hủy (nơi gọi dùng lại nhiều lần).
static func new_burst(anim: StringName, amount: int, speed: float, life: float, gravity := -9.8, size := 1.0,
		tint := Color.WHITE, spread := 70.0, dir := Vector3.UP, animate := false, grow := 1.0, emit_time := 0.0) -> CPUParticles3D:
	var at := FRAMES.get_frame_texture(anim, 0) as AtlasTexture
	var n := FRAMES.get_frame_count(anim)
	var p := CPUParticles3D.new()
	p.mesh = _part([&"hạt", anim, size], func() -> QuadMesh:
		var mesh := QuadMesh.new()
		mesh.size = at.region.size * PX * size
		mesh.material = MaterialBank.shared([&"queen_burst", anim], func() -> StandardMaterial3D:
			var m := StandardMaterial3D.new()
			m.albedo_texture = at.atlas
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.vertex_color_use_as_albedo = true
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.particles_anim_h_frames = n
			m.particles_anim_v_frames = 1
			m.particles_anim_loop = false
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if ADD_ANIMS.has(anim):
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			return m)
		return mesh)
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.local_coords = false
	if emit_time != 0.0:
		p.one_shot = false
		p.explosiveness = 0.0
	else:
		p.one_shot = true
		p.explosiveness = 1.0
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.angle_min = 0.0
	p.angle_max = 0.0
	if animate:
		p.anim_speed_min = 1.0
		p.anim_speed_max = 1.0
	else:
		p.anim_offset_max = 1.0
	p.color_ramp = _part([&"màu", tint], func() -> Gradient:
		var ramp := Gradient.new()
		ramp.set_color(0, tint)
		ramp.set_color(1, Color(tint, 0.0))
		ramp.add_point(0.6, tint)
		return ramp)
	if grow != 1.0:
		p.scale_amount_curve = _part([&"phồng", grow], func() -> Curve:
			var c := Curve.new()
			c.add_point(Vector2(0, 1.0 / grow))
			c.add_point(Vector2(1, 1.0))
			return c)
		p.scale_amount_min = grow
		p.scale_amount_max = grow
	return p

## Mảnh vụn văng (p_shard_<kind>) + khói tại pos.
static func debris(parent: Node, pos: Vector3, kind: StringName, amount := 8, speed := 6.0) -> void:
	var shard := StringName("p_shard_" + str(kind))
	burst(parent, shard, pos + Vector3.UP * 0.3, amount, speed, 0.7, -18.0, 2.0, Color.WHITE, 75.0)
	burst(parent, &"p_smoke_puff", pos + Vector3.UP * 0.4, maxi(amount / 3, 2), 1.5, 0.7, 0.5, 2.0,
		Color(0.55, 0.5, 0.45, 0.6), 90.0, Vector3.UP, true, 2.0)

# =================== Sprite cộng sáng ===================

## Sprite hoà màu CỘNG (manifest blend "add": quầng sáng, cột sáng, tàn lửa).
## AnimatedSprite3D không có blend add → QuadMesh + StandardMaterial3D, đổi frame bằng uv1_offset.
class AddSprite extends MeshInstance3D:
	var frames := 1
	var fps := 12.0
	var looping := true
	var _t := 0.0
	var _shown := 0
	var _mat: StandardMaterial3D
	var _kind := []
	## Loại quầng → vật liệu của các quầng đã tan. Chép một vật liệu mới mất 1,5 ms trên Samsung A51, mỗi viên gai có 3 quầng.
	static var _spare := {}
	var modulate := Color.WHITE:
		set(v):
			modulate = v
			if _mat:
				_mat.albedo_color = v

	func setup(anim: StringName, billboard: bool) -> void:
		var at := FRAMES.get_frame_texture(anim, 0) as AtlasTexture
		frames = FRAMES.get_frame_count(anim)
		fps = FRAMES.get_animation_speed(anim)
		looping = FRAMES.get_animation_loop(anim)
		mesh = QueenFx._part([&"quầng", anim], func() -> QuadMesh:
			var q := QuadMesh.new()
			q.size = at.region.size * PX
			var off: Vector2 = OFFSETS.get(anim, Vector2.ZERO)
			q.center_offset = Vector3(off.x, off.y, 0.0) * PX
			return q)
		_kind = [anim, billboard]
		if not _spare.has(_kind):
			_spare[_kind] = []
		_mat = _spare[_kind].pop_back()
		if _mat == null:
			_mat = _new_material(at, anim, billboard)
		_mat.uv1_offset = Vector3.ZERO
		_mat.albedo_color = modulate
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _new_material(at: AtlasTexture, anim: StringName, billboard: bool) -> StandardMaterial3D:
		return MaterialBank.shared([&"queen_glow", anim, billboard], func() -> StandardMaterial3D:
			var m := StandardMaterial3D.new()
			m.albedo_texture = at.atlas
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = false
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
			m.billboard_keep_scale = true
			m.uv1_scale = Vector3(1.0 / frames, 1.0, 1.0)
			return m).duplicate()      # mỗi quầng tự đổi màu và khung hình

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and _mat:
			_spare[_kind].append(_mat)

	func _process(delta: float) -> void:
		_t += delta
		var f := int(_t * fps)
		f = f % frames if looping else mini(f, frames - 1)
		if f == _shown:
			return
		_shown = f
		_mat.uv1_offset = Vector3(float(f) / frames, 0.0, 0.0)

## Sprite cộng sáng tại pos (billboard), sống life giây rồi mờ dần. life <= 0: sống tới khi bị free.
## p_glow_ground nằm phẳng trên đất, size = bán kính (m).
static func glow(parent: Node, anim: StringName, pos: Vector3, life := 0.0, size := 1.0,
		tint := Color.WHITE) -> AddSprite:
	if parent == null or not FRAMES.has_animation(anim):
		return null
	var flat := anim == &"p_glow_ground"
	var s := AddSprite.new()
	s.setup(anim, not flat)
	s.modulate = tint
	parent.add_child(s)
	if flat:
		lay_flat(s, pos, size, &"p_glow_ground")
	else:
		s.global_position = pos
		s.scale = Vector3.ONE * size
	if life > 0.0:
		fade_out(s, life, minf(0.3, life * 0.5))
	return s

# =================== Bóng blob ===================

## Bóng elip mềm dưới chân (thay bóng đổ 3D của sprite). Nằm phẳng, top_level.
## follow: tự bám node cha mỗi frame vật lý, dò mặt sàn bên dưới; bay càng cao bóng càng nhỏ và nhạt
## (scale = max(0,25; 1 − độ cao / fade_height)). Không follow: đứng yên, nơi gọi tự đặt vị trí / scale.
class BlobShadow extends MeshInstance3D:
	static var _mat: StandardMaterial3D
	var follow := false
	var alpha := 0.45
	var fade_height := 6.9
	var ground_mask := 1

	func setup(radius_m: float) -> void:
		if _mat == null:
			var g := Gradient.new()
			g.set_color(0, Color(0, 0, 0, 1))
			g.set_color(1, Color(0, 0, 0, 0))
			g.add_point(0.5, Color(0, 0, 0, 0.8))
			var tex := GradientTexture2D.new()
			tex.gradient = g
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			_mat = StandardMaterial3D.new()
			_mat.albedo_texture = tex
			_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var m := PlaneMesh.new()
		m.size = Vector2.ONE * radius_m * 2.0
		mesh = m
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sorting_offset = -0.5
		top_level = true
		set_alpha(alpha)

	func set_alpha(a: float) -> void:
		alpha = a
		transparency = 1.0 - clampf(a, 0.0, 1.0)

	func _physics_process(_delta: float) -> void:
		if not follow:
			set_physics_process(false)
			return
		var o := get_parent() as Node3D
		if o == null:
			return
		var from := o.global_position + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 14.0, ground_mask)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		visible = not hit.is_empty()
		if hit.is_empty():
			return
		var k := maxf(0.25, 1.0 - maxf(o.global_position.y - hit.position.y, 0.0) / fade_height)
		global_position = hit.position + Vector3.UP * 0.03
		global_basis = Basis.from_scale(Vector3.ONE * k)
		transparency = 1.0 - alpha * k

## Tạo bóng blob bán kính radius_m (alpha 0,45) làm con của parent. follow: tự bám parent + dò sàn.
static func blob_shadow(parent: Node, radius_m: float, follow := false, alpha := 0.45) -> BlobShadow:
	if parent == null:
		return null
	var s := BlobShadow.new()
	s.follow = follow
	s.alpha = alpha
	s.setup(radius_m)
	parent.add_child(s)
	return s

## Tắt bóng đổ 3D của n và mọi sprite con (thay bằng blob_shadow).
static func no_cast_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		if c is SpriteBase3D:
			no_cast_shadow(c)

# =================== Mũi tên mép màn hình ===================

## Mũi tên kẹp mép màn hình (cách 14 px) chỉ về điểm rơi ngoài khung, sống life giây.
static func edge_arrow(parent: Node, target: Vector3, life: float) -> void:
	if parent == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = FRAMES
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2.ONE * 2.0
	spr.play(&"fx_edge_arrow")
	layer.add_child(spr)
	parent.add_child(layer)
	var update := func(_t: float) -> void:
		var cam := layer.get_viewport().get_camera_3d()
		if cam == null:
			return
		var rect := layer.get_viewport().get_visible_rect()
		var sp := cam.unproject_position(target)
		var onscreen := rect.grow(-8.0).has_point(sp) and not cam.is_position_behind(target)
		spr.visible = not onscreen
		var c := rect.size * 0.5
		var d := sp - c
		if cam.is_position_behind(target):
			d = -d
		if d.length() < 1.0:
			return
		var m := 14.0 + 24.0
		var k := minf((c.x - m) / maxf(absf(d.x), 0.001), (c.y - m) / maxf(absf(d.y), 0.001))
		spr.position = c + d * k
		spr.rotation = d.angle()
	var tw := layer.create_tween()
	tw.tween_method(update, 0.0, 1.0, life)
	tw.tween_callback(layer.queue_free)

# =================== Giật lùi ===================

## Boss giật lùi px điểm ảnh màn hình ngược hướng bắn rồi về chỗ (0,1 s). Dịch offset của Sprite3D.
static func recoil(spr: Sprite3D, dir: Vector3, px: float) -> void:
	if spr == null:
		return
	var cam := spr.get_viewport().get_camera_3d()
	if cam == null:
		return
	var a := cam.unproject_position(spr.global_position)
	var b := cam.unproject_position(spr.global_position + dir)
	var d := (b - a).normalized()
	var base: Vector2 = spr.get_meta(&"recoil_base", spr.offset)
	spr.set_meta(&"recoil_base", base)
	var tw := spr.create_tween()
	tw.tween_property(spr, "offset", base + Vector2(-d.x, d.y) * px, 0.04)
	tw.tween_property(spr, "offset", base, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

static func _base_of(anim: StringName) -> StringName:
	var a := str(anim)
	for b in GROUND_RADIUS_PX:
		if a.begins_with(str(b)):
			return b
	return &""
