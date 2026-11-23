class_name CameraFocusStep
extends CutsceneStep

## Chuyển sang góc máy pcam (PhantomCamera3D đặt trong map) và chờ lia xong.
## Để trống pcam = trả về camera bám người chơi.
## Thời gian và kiểu lia chỉnh ở Tween Resource của camera ĐÍCH.
@export var pcam: PhantomCamera3D

func run() -> void:
	if pcam:
		await CutsceneDirector.focus_camera(pcam)
	else:
		await CutsceneDirector.release_camera()
