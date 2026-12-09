class_name CameraDollyStep
extends CutsceneStep

## Trượt một PhantomCamera3D (không follow) từ vị trí hiện tại tới to_point trong duration giây,
## xoay theo hướng của to_point. Dùng cho cảnh máy quay chạy qua khung hình trước khi chuyển góc.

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

func run() -> void:
	if pcam == null or to_point == null:
		push_warning("%s: chưa gán pcam hoặc to_point" % name)
		return
	if from_point:
		pcam.global_transform = from_point.global_transform
	var a := pcam.global_transform
	var b := to_point.global_transform
	var tw := pcam.create_tween().set_trans(transition).set_ease(ease_type)
	tw.tween_method(func(t: float): pcam.global_transform = a.interpolate_with(b, t), 0.0, 1.0, duration)
	if wait:
		await tw.finished
