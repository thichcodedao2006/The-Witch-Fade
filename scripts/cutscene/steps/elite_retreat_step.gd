class_name EliteRetreatStep
extends CutsceneStep

## CutsceneStep diễn hoạt con Ong Tinh Anh sống cuối cùng hoảng loạn bay rút vào hang ong:
## 1. Camera đặt ở khoảng trống sạch cây phía trước cửa hang, xoay theo dõi con Ong Tinh Anh đang bay rút.
## 2. Con Ong bay về cửa hang và chui sâu vào vòm tối rồi biến mất (các ong thường còn sót tản rút theo).
## 3. Camera hạ thấp xuống dưới tán cây và zoom gần hướng thẳng mặt trước cửa hang (tránh hoàn toàn bị cây che).

@export var controller: EliteBeeGuardController
@export var beehive_mound: Node3D
@export var retreat_pcam: PhantomCamera3D
## Các điểm mốc gắn trong hệ tọa độ local của BeehiveMound (nên luôn đúng trục dù xoay hang).
@export var approach_point: Node3D
@export var inside_cave_point: Node3D
@export var cam_final_point: Node3D
@export var look_target_point: Node3D
@export var fly_duration: float = 2.0
@export var settle_duration: float = 0.85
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
		else beehive_mound.to_global(Vector3(0.0, 1.85, 7.6))
	var approach_pos := approach_node.global_position if approach_node != null \
		else beehive_mound.to_global(Vector3(0.0, 2.0, 13.8))
	var inside_pos := inside_node.global_position if inside_node != null \
		else beehive_mound.to_global(Vector3(0.0, 1.5, 4.0))

	# Điểm dừng camera thấp, gần cửa hang và nằm gọn trong khoảng trống sạch cây
	var final_cam_pos := final_cam_node.global_position if final_cam_node != null \
		else beehive_mound.to_global(Vector3(0.0, 3.0, 16.5))

	# Điểm bắt đầu camera: lấy ở độ cao vừa phải (nằm trọn trong vùng thoáng cây phía trước hang)
	# hơi dịch nhẹ về phía con Ong Tinh Anh để góc lia từ Ong → cửa hang thật tự nhiên và không bị cây che.
	var elite_start := elite.global_position if is_instance_valid(elite) else (approach_pos + Vector3(3.0, 0.5, -5.0))
	var safe_start_pos := beehive_mound.to_global(Vector3(-2.6, 5.2, 20.5))
	var blend_toward_elite := elite_start - approach_pos
	blend_toward_elite.y = 0.0
	if blend_toward_elite.length() > 3.5:
		blend_toward_elite = blend_toward_elite.normalized() * 3.5
	var start_cam_pos := safe_start_pos + blend_toward_elite * 0.45
	# Giữ camera nằm trong dải thoáng cây (tránh tiến quá sâu vào rìa cây phía Đông x >= 111)
	start_cam_pos.x = minf(start_cam_pos.x, 110.2)
	start_cam_pos.y = clampf(start_cam_pos.y, 9.8, 11.6)

	# Khởi tạo góc nhìn camera hướng thẳng vào con Ong Tinh Anh trước khi kích hoạt priority
	var initial_look := elite_start + Vector3.UP * 1.25
	retreat_pcam.global_position = start_cam_pos
	retreat_pcam.look_at(initial_look, Vector3.UP)
	await CutsceneDirector.focus_camera(retreat_pcam)

	# Cho con Ong Tinh Anh + các ong thường còn sót thoát khỏi trạng thái WorldHold để bay trong cutscene
	var escorts := controller.get_remaining_escorts()
	if is_instance_valid(elite):
		_prepare_scripted_flyer(elite)
		elite.play_anim(elite.anim_hurt)
		get_tree().call_group(Constants.Groups.CAMERA_RIG, "shake", 0.14, 0.25)
	for esc in escorts:
		_prepare_scripted_flyer(esc)
		_flee_escort(esc, inside_pos)

	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return

	# Pha bay rút lui: đường cong Bezier bậc 2 từ vị trí hiện tại → trước cửa hang → sâu vào miệng hang
	if is_instance_valid(elite):
		elite.play_anim(elite.anim_chase)
		var p0 := elite.global_position
		var p1 := approach_pos + Vector3(0.0, 0.9, 0.0)
		var p2 := inside_pos
		var base_scale := elite.scale

		var elapsed := 0.0
		var dur := maxf(fly_duration, 0.4)
		while elapsed < dur:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			elapsed += get_process_delta_time()
			var t := clampf(elapsed / dur, 0.0, 1.0)
			# Tốc độ tăng dần khi lao vào cửa hang
			var e_t := t * t * (3.0 - 2.0 * t)

			if is_instance_valid(elite):
				var prev_pos := elite.global_position
				var q0 := p0.lerp(p1, e_t)
				var q1 := p1.lerp(p2, e_t)
				var cur_pos := q0.lerp(q1, e_t)
				elite.global_position = cur_pos
				var move_dir := cur_pos - prev_pos
				if move_dir.length_squared() > 0.0001:
					elite.face_direction(move_dir)
				# Khi bắt đầu lọt vào vòm hang tối (t > 0.72): thu nhỏ & mờ dần vào bóng tối
				if t > 0.72:
					var fade_k := clampf((t - 0.72) / 0.28, 0.0, 1.0)
					elite.scale = base_scale * lerpf(1.0, 0.25, fade_k)
					if elite.sprite != null:
						elite.sprite.modulate.a = lerpf(1.0, 0.0, fade_k)

			# Camera đồng thời di chuyển & hạ dần độ cao về vị trí thấp trước cửa hang,
			# xoay nhìn bám từ con Ong chuyển mượt sang chính diện miệng hang!
			var cam_pos := start_cam_pos.lerp(final_cam_pos, e_t)
			var track_target: Vector3 = (elite.global_position + Vector3.UP * 1.1) if is_instance_valid(elite) else mouth_pos
			var look_blend := clampf((t - 0.55) / 0.45, 0.0, 1.0)
			var aim_pos := track_target.lerp(mouth_pos, look_blend)
			retreat_pcam.global_position = cam_pos
			retreat_pcam.look_at(aim_pos, Vector3.UP)

		if is_instance_valid(elite):
			elite.queue_free()

	for esc in escorts:
		if is_instance_valid(esc):
			esc.queue_free()

	# Pha lắng đọng: hạ thêm một chút & zoom gần hướng thẳng chính diện mặt trước cửa hang
	var zoom_cam_pos := final_cam_pos.lerp(mouth_pos, 0.16)
	zoom_cam_pos.y = final_cam_pos.y - 0.25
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

	# Bật cờ đã phát hiện cửa hang & hoàn tất sự kiện Ong Tinh Anh rút lui
	if retreated_flag != "":
		WorldState.set_flag(retreated_flag, true)
	if found_flag != "":
		WorldState.set_flag(found_flag, true)
	if is_instance_valid(controller):
		controller.queue_free()


func _prepare_scripted_flyer(e: EnemyCharacter) -> void:
	e.set_held(false)
	e.process_mode = Node.PROCESS_MODE_DISABLED
	if e.anim_player != null:
		e.anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	var body_col := e.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_col != null:
		body_col.set_deferred("disabled", true)
	e.velocity = Vector3.ZERO


func _flee_escort(esc: EnemyCharacter, cave_pos: Vector3) -> void:
	if not is_instance_valid(esc):
		return
	esc.play_anim(esc.anim_chase)
	var start := esc.global_position
	var mid := cave_pos + Vector3(randf_range(-2.0, 2.0), 1.8, randf_range(-2.0, 2.0))
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(esc):
				return
			var p := start.lerp(mid, t).lerp(cave_pos, t)
			esc.global_position = p
			if t > 0.65 and esc.sprite != null:
				esc.sprite.modulate.a = lerpf(1.0, 0.0, (t - 0.65) / 0.35),
		0.0, 1.0, 1.25
	)
