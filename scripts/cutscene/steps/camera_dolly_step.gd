class_name CameraDollyStep
extends CutsceneStep

## Trượt một PhantomCamera3D (không follow) từ vị trí hiện tại tới to_point trong duration giây,
## xoay theo hướng của to_point. Dùng cho cảnh máy quay chạy qua khung hình trước khi chuyển góc.
## Bật to_player_camera: điểm cuối là đúng tư thế + FOV của camera bám người chơi lúc chạy,
## để bước Sweep sau đó trả camera mà không còn cú giật.

@export var pcam: PhantomCamera3D
## Điểm cuối (B). Dùng Marker3D đặt sẵn vị trí và hướng nhìn mong muốn.
@export var to_point: Node3D
## (Tùy chọn) Điểm đầu (A). Để trống = bắt đầu từ chỗ pcam đang đứng.
@export var from_point: Node3D
@export var duration := 3.5
@export var transition: Tween.TransitionType = Tween.TRANS_SINE
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT
## Tắt: bước sau chạy song song với cú trượt.
@export var wait := true

@export_group("Hạ cánh vào camera người chơi")
## Bật: bỏ qua to_point, điểm cuối = tư thế PlayerPCamera đọc lúc bước này chạy.
@export var to_player_camera := false
## PlayerPCamera trong map (cùng đường dẫn CameraSweepStep dùng).
@export var player_pcam_path := NodePath("GameCamera/PlayerPCamera")
## Bật: FOV đổi dần về FOV của camera đích (chỉ khi to_player_camera).
@export var match_fov := true

@export_group("Nhịp riêng từng thành phần")
## Nhịp nâng độ cao trên quãng đường. 1 = đều. >1 = lướt thấp lâu rồi mới nâng. <1 = nâng sớm.
@export_exp_easing var rise_curve := 1.0
## Nhịp xoay về hướng đích. 1 = đều. >1 = giữ hướng ban đầu lâu hơn rồi mới xoay.
@export_exp_easing var turn_curve := 1.0

func run() -> void:
	if pcam == null:
		push_warning("%s: chưa gán pcam" % name)
		return
	var target := _target_pcam() if to_player_camera else null
	var end_node: Node3D = target if target else to_point
	if end_node == null:
		push_warning("%s: chưa gán to_point (hoặc không tìm thấy %s)" % [name, player_pcam_path])
		return
	if from_point:
		pcam.global_transform = from_point.global_transform
	var a := pcam.global_transform
	var b := end_node.global_transform
	var qa := Quaternion(a.basis.orthonormalized())
	var qb := Quaternion(b.basis.orthonormalized())
	var fov_a: float = pcam.fov
	var fov_b: float = target.fov if target and match_fov else fov_a

	var tw := pcam.create_tween().set_trans(transition).set_ease(ease_type)
	tw.tween_method(func(t: float):
		var pos := a.origin.lerp(b.origin, t)
		pos.y = lerpf(a.origin.y, b.origin.y, ease(t, rise_curve))
		var rot := qa.slerp(qb, ease(t, turn_curve))
		pcam.global_transform = Transform3D(Basis(rot), pos)
		if fov_b != fov_a:
			pcam.fov = lerpf(fov_a, fov_b, t)
	, 0.0, 1.0, duration)
	if wait:
		await tw.finished

func _target_pcam() -> PhantomCamera3D:
	var scene := get_tree().current_scene
	return scene.get_node_or_null(player_pcam_path) as PhantomCamera3D if scene else null
