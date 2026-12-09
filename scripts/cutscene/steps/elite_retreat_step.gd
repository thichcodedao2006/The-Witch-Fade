class_name EliteRetreatStep
extends CutsceneStep

## CutsceneStep diễn hoạt con Ong Tinh Anh sống cuối cùng rút vào hang với 3 nhịp có cảm xúc:
## 1. Giật mình bị thương (hurt) và lùi lại chao đảo; xóa sạch chớp trắng & VFX chiêu dính trên ong.
## 2. Vỗ cánh bốc lên cao (fly_high), bay lượn hình chữ S né cây kèm nhấp nhô & đổi đúng sprite 8 hướng.
## 3. Chúc đầu bổ nhào (dive) chui thẳng vào phần giữa-dưới vòm cửa hang (có bù trừ offset Sprite3D).
## Camera dùng góc rộng hơn (FOV ~40° trên EliteRetreatCam) và nằm gọn trong vùng trống sạch cây phía trước hang.

@export var controller: EliteBeeGuardController
@export var beehive_mound: Node3D
@export var retreat_pcam: PhantomCamera3D
## Các điểm mốc gắn trong hệ tọa độ local của BeehiveMound (nên luôn đúng trục dù xoay hang).
@export var approach_point: Node3D
@export var inside_cave_point: Node3D
@export var cam_final_point: Node3D
@export var look_target_point: Node3D
@export var recoil_duration: float = 0.55
@export var soar_duration: float = 1.85
@export var dive_duration: float = 1.15
@export var settle_duration: float = 0.65
@export var retreated_flag: String = "moc.khu1.t3_elite_retreated"
@export var found_flag: String = "moc.hive.found"


func run() -> void:
	if controller == null or beehive_mound == null or retreat_pcam == null:
		push_warning("%s: thiếu controller, beehive_mound hoặc retreat_pcam" % name)
		return

	var elite := controller.retreating_elite
	var look_node := look_target_point if look_target_point != null else beehive_mound.get_node_or_null("CaveMouthLookPoint") as Node3D
	var approach_node := approach_point if approach_point != null else beehive_mound.get_node_or_null("EliteApproachPoint") as Node3D
	var inside_node := inside_cave_point if inside_cave_point != null else beehive_mound.get_node_or_null("EliteInsidePoint") as Node3D
	var final_cam_node := cam_final_point if cam_final_point != null else beehive_mound.get_node_or_null("EliteCamFinalPoint") as Node3D

	var mouth_pos := look_node.global_position if look_node != null \
		else beehive_mound.to_global(Vector3(0.0, 1.35, 7.6))
	var approach_pos := approach_node.global_position if approach_node != null \
		else beehive_mound.to_global(Vector3(0.0, 2.0, 13.8))
	# Điểm mục tiêu cho THÂN HÌNH ẢNH con ong chui gọn vào phần giữa-dưới cửa hang (~0.7-0.9m trên sàn hang)
	var mouth_entry_body := beehive_mound.to_global(Vector3(0.0, 1.0, 7.8))
	var inside_body_pos := inside_node.global_position if inside_node != null \
		else beehive_mound.to_global(Vector3(0.0, 0.85, 4.0))

	# Điểm dừng camera thoáng & thấp nằm trong vùng trống sạch cây phía trước hang (x <= 110)
	var final_cam_pos := final_cam_node.global_position if final_cam_node != null \
		else beehive_mound.to_global(Vector3(0.0, 3.3, 19.2))
	final_cam_pos.x = minf(final_cam_pos.x, 110.2)

	# Điểm bắt đầu camera tầm trung-cao trong vùng trống cây, kéo thoáng hơn để thấy trọn cảnh lượn
	var elite_start := elite.global_position if is_instance_valid(elite) else (approach_pos + Vector3(3.0, 0.5, -5.0))
	var safe_start_pos := beehive_mound.to_global(Vector3(-2.0, 6.8, 22.8))
	var blend_toward_elite := elite_start - approach_pos
	blend_toward_elite.y = 0.0
	if blend_toward_elite.length() > 2.8:
		blend_toward_elite = blend_toward_elite.normalized() * 2.8
	var start_cam_pos := safe_start_pos + blend_toward_elite * 0.35
	start_cam_pos.x = minf(start_cam_pos.x, 110.2)
	start_cam_pos.y = clampf(start_cam_pos.y, 11.2, 13.0)

	# Điểm camera trung gian (thoáng rộng, vẫn sạch cây) trước khi hạ thấp ở nhịp bổ nhào
	var mid_cam_pos := beehive_mound.to_global(Vector3(1.4, 5.5, 21.0))
	mid_cam_pos.x = minf(mid_cam_pos.x, 110.2)

	# Chuẩn bị con Ong Tinh Anh và các ong hộ vệ: xóa sạch trắng sáng HitFlash & mọi VFX trạng thái
	var escorts := controller.get_remaining_escorts()
	var base_scale := elite.scale if is_instance_valid(elite) else Vector3.ONE
	var base_sprite_offset_y := _get_sprite_center_y(elite)
	if is_instance_valid(elite):
		_prepare_scripted_flyer(elite)
	for esc in escorts:
		_prepare_scripted_flyer(esc)

	# Hướng camera vào con Ong Tinh Anh và chuyển mượt từ camera gameplay sang camera cutscene
	var initial_look := elite_start + Vector3.UP * base_sprite_offset_y
	retreat_pcam.global_position = start_cam_pos
	retreat_pcam.look_at(initial_look, Vector3.UP)
	await CutsceneDirector.focus_camera(retreat_pcam)
	if not is_inside_tree():
		return

	# Dọn lại 1 lần nữa sau focus_camera đề phòng hiệu ứng trễ 1 frame
	if is_instance_valid(elite):
		_clear_visual_effects(elite)
	for esc in escorts:
		_clear_visual_effects(esc)

	# ===================== NHỊP 1: Giật mình bị thương (hurt) & lùi chao đảo =====================
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	var away_dir := Vector3.ZERO
	if is_instance_valid(elite):
		if player != null:
			away_dir = elite.global_position - player.global_position
		else:
			away_dir = approach_pos - elite.global_position
		away_dir.y = 0.0
		away_dir = away_dir.normalized() if away_dir.length_squared() > 0.01 else Vector3(-0.8, 0.0, 0.6).normalized()
		_play_scripted_anim(elite, elite.anim_hurt, -away_dir, true, 1.0)
		get_tree().call_group(Constants.Groups.CAMERA_RIG, "shake", 0.14, 0.25)

	# Các ong thường còn sót vỗ cánh bay vọt tản về phía giữa-dưới cửa hang
	for esc in escorts:
		_flee_escort(esc, inside_body_pos)

	var recoil_start := elite.global_position if is_instance_valid(elite) else elite_start
	var recoil_end := recoil_start + away_dir * 1.65 + Vector3(0.0, 0.65, 0.0)
	var elapsed := 0.0
	var r_dur := maxf(recoil_duration, 0.25)
	while elapsed < r_dur:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		var t := clampf(elapsed / r_dur, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 2.0)
		if is_instance_valid(elite):
			var wobble := sin(t * PI * 3.0) * 0.22 * (1.0 - t)
			var side := away_dir.cross(Vector3.UP).normalized()
			elite.global_position = recoil_start.lerp(recoil_end, ease_out) + side * wobble
		var aim1 := _get_body_world_pos(elite, mouth_pos)
		retreat_pcam.global_position = start_cam_pos
		retreat_pcam.look_at(aim1, Vector3.UP)

	# ===================== NHỊP 2: Vỗ cánh bốc lên cao (fly_high) lượn hình chữ S =====================
	# Đỉnh điểm lượn trước cửa hang giữ vừa phải để khi bổ nhào xuống cửa hang trông mượt tự nhiên
	var approach_high := approach_pos + Vector3(0.0, 1.45, 0.0)
	var p0 := elite.global_position if is_instance_valid(elite) else recoil_end
	var flight_vec := approach_high - p0
	var flat_flight := Vector3(flight_vec.x, 0.0, flight_vec.z)
	var flight_dir := flat_flight.normalized() if flat_flight.length_squared() > 0.04 else Vector3(-0.9, 0.0, 0.43).normalized()
	var right_vec := flight_dir.cross(Vector3.UP).normalized()

	var s_amp := clampf(flat_flight.length() * 0.36, 2.6, 4.2)
	var c1 := p0.lerp(approach_high, 0.33) + right_vec * s_amp + Vector3(0.0, 2.0, 0.0)
	var c2 := p0.lerp(approach_high, 0.72) - right_vec * (s_amp * 0.82) + Vector3(0.0, 1.45, 0.0)
	c1.x = minf(c1.x, 110.2)
	c2.x = minf(c2.x, 110.2)

	if is_instance_valid(elite):
		_play_scripted_anim(elite, "fly_high", c1 - p0, true, 1.35)

	elapsed = 0.0
	var s_dur := maxf(soar_duration, 0.5)
	while elapsed < s_dur:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		var t := clampf(elapsed / s_dur, 0.0, 1.0)
		var u := t * t * (3.0 - 2.0 * t)

		if is_instance_valid(elite):
			var prev_pos := elite.global_position
			var cur_pos := _cubic_bezier(p0, c1, c2, approach_high, u)
			cur_pos.y += sin(t * PI * 4.5) * 0.30 * sin(t * PI)
			elite.global_position = cur_pos
			var move_dir := cur_pos - prev_pos
			if move_dir.length_squared() > 0.0001:
				_play_scripted_anim(elite, "fly_high", move_dir, false, 1.35)

		var cam_pos := start_cam_pos.lerp(mid_cam_pos, u)
		var track_target := _get_body_world_pos(elite, mouth_pos)
		retreat_pcam.global_position = cam_pos
		retreat_pcam.look_at(track_target, Vector3.UP)

	# ===================== NHỊP 3: Chúc đầu bổ nhào (dive) chui sát phần giữa-dưới cửa tổ =====================
	# Làm việc trực tiếp theo tọa độ THÂN HÌNH ẢNH rồi trừ ngược sprite_offset * scale để thân ong chui đúng giữa-dưới cửa hang!
	var dive_body_start := _get_body_world_pos(elite, approach_high + Vector3.UP * base_sprite_offset_y)
	var dive_body_ctrl := mouth_entry_body + Vector3(0.0, 0.25, 0.0)

	if is_instance_valid(elite):
		_play_scripted_anim(elite, "dive", inside_body_pos - dive_body_start, true, 1.25)

	elapsed = 0.0
	var d_dur := maxf(dive_duration, 0.35)
	while elapsed < d_dur:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		var t := clampf(elapsed / d_dur, 0.0, 1.0)
		var dive_u := pow(t, 1.35)

		var cur_body_pos := mouth_entry_body
		if is_instance_valid(elite):
			var prev_body := _get_body_world_pos(elite, dive_body_start)
			var q0 := dive_body_start.lerp(dive_body_ctrl, dive_u)
			var q1 := dive_body_ctrl.lerp(inside_body_pos, dive_u)
			cur_body_pos = q0.lerp(q1, dive_u)

			var scale_factor := 1.0
			if t > 0.65:
				var fade_k := clampf((t - 0.65) / 0.35, 0.0, 1.0)
				scale_factor = lerpf(1.0, 0.3, fade_k)
				elite.scale = base_scale * scale_factor
				if elite.sprite != null:
					elite.sprite.modulate.a = lerpf(1.0, 0.0, fade_k)

			# Đặt gốc node thấp hơn thân hình ảnh đúng bằng sprite_offset hiện tại để thân ong chui đúng giữa-dưới cửa hang
			elite.global_position = cur_body_pos - Vector3(0.0, base_sprite_offset_y * scale_factor, 0.0)
			var move_dir := cur_body_pos - prev_body
			if move_dir.length_squared() > 0.0001:
				_play_scripted_anim(elite, "dive", move_dir, false, 1.25)

		# Camera hạ thấp xuống góc thoáng chính diện cửa hang (không zoom quá sát)
		var cam_u := t * t * (3.0 - 2.0 * t)
		var cam_pos := mid_cam_pos.lerp(final_cam_pos, cam_u)
		var look_blend := clampf((t - 0.35) / 0.65, 0.0, 1.0)
		var aim_pos := cur_body_pos.lerp(mouth_pos, look_blend)
		retreat_pcam.global_position = cam_pos
		retreat_pcam.look_at(aim_pos, Vector3.UP)

	if is_instance_valid(elite):
		elite.queue_free()
	for esc in escorts:
		if is_instance_valid(esc):
			esc.queue_free()

	# Pha lắng đọng nhẹ: giữ góc thoáng nhìn trọn vòm cửa hang & tán cây vàng ngụy trang (chỉ tiến nhẹ 8%)
	var zoom_cam_pos := final_cam_pos.lerp(mouth_pos, 0.08)
	zoom_cam_pos.y = final_cam_pos.y - 0.15
	var start_xf := retreat_pcam.global_transform
	var end_xf := Transform3D(Basis.IDENTITY, zoom_cam_pos).looking_at(mouth_pos, Vector3.UP)
	var tw := retreat_pcam.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(
		func(k: float) -> void:
			if is_instance_valid(retreat_pcam):
				retreat_pcam.global_transform = start_xf.interpolate_with(end_xf, k),
		0.0, 1.0, maxf(settle_duration, 0.2)
	)
	await tw.finished

	if retreated_flag != "":
		WorldState.set_flag(retreated_flag, true)
	if found_flag != "":
		WorldState.set_flag(found_flag, true)
	if is_instance_valid(controller):
		controller.queue_free()


func _cubic_bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return inv * inv * inv * a + 3.0 * inv * inv * t * b + 3.0 * inv * t * t * c + t * t * t * d


func _get_sprite_center_y(e: EnemyCharacter) -> float:
	if is_instance_valid(e) and e.sprite != null:
		return e.sprite.offset.y * e.sprite.pixel_size * e.scale.y
	return 1.98


func _get_body_world_pos(e: EnemyCharacter, fallback: Vector3) -> Vector3:
	if not is_instance_valid(e):
		return fallback
	return e.global_position + Vector3(0.0, _get_sprite_center_y(e), 0.0)


func _prepare_scripted_flyer(e: EnemyCharacter) -> void:
	e.set_held(false)
	_clear_visual_effects(e)
	e.process_mode = Node.PROCESS_MODE_DISABLED
	if e.anim_player != null:
		e.anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	var body_col := e.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_col != null:
		body_col.set_deferred("disabled", true)
	e.velocity = Vector3.ZERO


func _clear_visual_effects(e: EnemyCharacter) -> void:
	if not is_instance_valid(e):
		return
	if e.hit_flash != null:
		e.hit_flash.reset()
	if e.sprite != null and e.sprite.material_override is ShaderMaterial:
		(e.sprite.material_override as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	if e.status != null:
		e.status.clear()
	for child in e.get_children():
		if child is AnimatedSprite3D or child.has_method("finish"):
			child.queue_free()


## Phát trực tiếp animation 8 hướng lên AnimationPlayer khi node cha đang DISABLED.
func _play_scripted_anim(
	e: EnemyCharacter,
	base_anim: String,
	dir_vec: Vector3 = Vector3.ZERO,
	force_restart: bool = false,
	speed_scale: float = 1.0
) -> void:
	if not is_instance_valid(e) or e.anim_player == null:
		return
	e.anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	e.anim_player.speed_scale = speed_scale

	var flat := Vector3(dir_vec.x, 0.0, dir_vec.z)
	if flat.length_squared() > 0.0001:
		e.direction = BaseCharacter.direction_to(e.global_position, e.global_position + flat, e.use_8_directions)

	var anim_name := e.resolve_animation(base_anim, e.direction)
	if anim_name == "":
		return
	if force_restart:
		e.anim_player.stop()
		e.anim_player.play(anim_name)
		return
	if e.anim_player.current_animation == anim_name and e.anim_player.is_playing():
		return
	var keep_pos := e.anim_player.is_playing() and e.anim_player.current_animation.begins_with(base_anim + "_")
	var prev_pos := e.anim_player.current_animation_position if keep_pos else 0.0
	e.anim_player.play(anim_name)
	if keep_pos and e.anim_player.current_animation_length > 0.0:
		e.anim_player.seek(fmod(prev_pos, e.anim_player.current_animation_length), true)


func _flee_escort(esc: EnemyCharacter, cave_body_pos: Vector3) -> void:
	if not is_instance_valid(esc):
		return
	var esc_off_y := _get_sprite_center_y(esc)
	var start_body := esc.global_position + Vector3(0.0, esc_off_y, 0.0)
	var side_off := Vector3(randf_range(-2.6, 2.6), randf_range(1.6, 2.5), randf_range(-2.6, 2.6))
	var mid_body := start_body.lerp(cave_body_pos, 0.5) + side_off
	_play_scripted_anim(esc, "fly_high", mid_body - start_body, true, 1.3)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(esc):
				return
			var prev := esc.global_position + Vector3(0.0, esc_off_y, 0.0)
			var p_body := start_body.lerp(mid_body, t).lerp(cave_body_pos, t)
			esc.global_position = p_body - Vector3(0.0, esc_off_y, 0.0)
			var md := p_body - prev
			if md.length_squared() > 0.0001:
				_play_scripted_anim(esc, "dive" if t > 0.6 else "fly_high", md, false, 1.3)
			if t > 0.65 and esc.sprite != null:
				esc.sprite.modulate.a = lerpf(1.0, 0.0, (t - 0.65) / 0.35),
		0.0, 1.0, 1.35
	)
