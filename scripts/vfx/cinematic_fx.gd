class_name CinematicFx
extends RefCounted

## Hiệu ứng dùng chung cho cutscene vùng Mộc: sét đánh, nhịp sáng, vòng sóng xung kích dán đất.
## Chỉ ghép các tài nguyên VFX có sẵn của Mộc Hươu (StagFx / vfx_mh) + đèn OmniLight tạm thời.

## Pixel size gốc của sprite Mộc Hươu (VFX vfx_mh vẽ theo tỉ lệ này).
const STAG_PX := 0.03125


## Một tia sét giáng xuống ground_pos: tia ART-BOLT3 + vết cháy dán đất + chớp màn hình + nhịp sáng + chớp mây.
## scale > 1 cho tia sét khổng lồ nhìn từ xa (vd. đỉnh núi nhìn từ Miếu).
## on_top = true: tia vẽ đè lên mọi thứ (không bị che). false: tia là vật thể thật trong cảnh, đồi / cây
## đứng trước thì che mất — dùng khi tia giáng xuống chỗ ở xa mà camera nhìn thấy mặt đất ở đó.
static func lightning(world: Node, ground_pos: Vector3, storm: StagStormSky = null,
		scale := 1.0, strength := 1.0, tint := Color(0.86, 0.9, 1.0), sound_cue := &"", on_top := true) -> void:
	if world == null:
		return
	var px := STAG_PX * scale
	var bolt := StagFx.spawn(world, "ART-BOLT3", 2, ground_pos, px, randf() < 0.5)
	if bolt:
		if on_top:
			bolt.no_depth_test = true
			bolt.render_priority = 2
		bolt.modulate = tint
	var scorch := StagFx.spawn_ground(world, "ART-BOLTG3", 2, ground_pos, px)
	if scorch:
		scorch.modulate = tint
	ScreenFX.flash(0.32 * strength, 0.22, Color(0.88, 0.92, 1.0))
	ScreenFX.shake(4.5 * strength)
	if storm != null and is_instance_valid(storm):
		storm.flash(1.0, 0.35)
	light_pulse(world, ground_pos + Vector3.UP * 6.0 * scale, Color(0.78, 0.84, 1.0), 9.0 * strength, 34.0 * scale, 0.4)
	if sound_cue != &"":
		AudioManager.play_at(sound_cue, ground_pos)


## Đèn OmniLight lóe lên energy rồi tắt dần trong fade giây, tự hủy.
static func light_pulse(world: Node, pos: Vector3, color: Color, energy: float, light_range: float,
		fade: float, rise := 0.04) -> OmniLight3D:
	if world == null:
		return null
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = light_range
	l.omni_attenuation = 0.9
	l.shadow_enabled = false
	l.light_energy = 0.0
	world.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", energy, maxf(rise, 0.01))
	tw.tween_property(l, "light_energy", 0.0, maxf(fade, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	return l


## Vòng sóng xung kích dán đất (tái dùng ART-BURSTG / ART-NOVAG của Mộc Hươu), có thể phóng to & nhuộm màu.
static func ground_ring(world: Node, base: String, phase: int, pos: Vector3, scale := 1.0,
		tint := Color.WHITE) -> AnimatedSprite3D:
	var ring := StagFx.spawn_ground(world, base, phase, pos, STAG_PX * scale)
	if ring:
		ring.modulate = tint
	return ring


## Hướng 8 chiều (chuỗi của BaseCharacter) từ from nhìn về to.
static func direction_towards(from: Vector3, to: Vector3) -> String:
	return BaseCharacter.direction_to(from, to, true)
