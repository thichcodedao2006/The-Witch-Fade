class_name CameraFovStep
extends CutsceneStep

## Đổi FOV của camera đang dùng bằng tween, KHÔNG chuyển góc máy.
## Zoom ra: đặt target_fov lớn hơn FOV hiện tại (PlayerPCamera = 25).
## Zoom về: bật restore để trả lại đúng FOV gốc đã lưu ở lần đổi đầu tiên.

## Để trống = camera đang active (thường là PlayerPCamera).
@export var pcam: PhantomCamera3D
## FOV muốn tới. Bỏ qua khi restore = true.
@export_range(1.0, 120.0, 0.5) var target_fov := 35.0
## Trả về FOV gốc thay vì target_fov.
@export var restore := false
@export var duration := 0.8
@export var transition: Tween.TransitionType = Tween.TRANS_SINE
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT
## Bật: cutscene chờ zoom xong mới sang bước kế. Tắt: zoom chạy song song với bước sau.
@export var wait := true

const BASE_FOV_META := &"_cutscene_base_fov"

func run() -> void:
	var cam := pcam if pcam else _active_pcam()
	if cam == null:
		push_warning("%s: không tìm thấy PhantomCamera3D" % name)
		return
	# Lưu FOV gốc ở lần đổi đầu tiên để bước restore trả về đúng giá trị.
	if not cam.has_meta(BASE_FOV_META):
		cam.set_meta(BASE_FOV_META, cam.fov)
	var to: float = cam.get_meta(BASE_FOV_META) if restore else target_fov
	if restore:
		cam.remove_meta(BASE_FOV_META)

	var tween := cam.create_tween().set_trans(transition).set_ease(ease_type)
	tween.tween_property(cam, "fov", to, duration)
	if wait:
		await tween.finished

func _active_pcam() -> PhantomCamera3D:
	var c := get_viewport().get_camera_3d()
	var host := c.get_node_or_null("PhantomCameraHost") as PhantomCameraHost if c else null
	return host.get_active_pcam() as PhantomCamera3D if host else null
