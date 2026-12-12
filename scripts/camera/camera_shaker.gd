class_name CameraShaker
extends Node

## Nhận lệnh rung (call_group "camera_rig" → shake) và phát noise qua PhantomCameraNoiseEmitter3D.
## Giữ nguyên chữ ký shake(strength mét, duration giây) của CameraRig cũ nên skill không phải sửa.

@export var emitter: PhantomCameraNoiseEmitter3D
## Noise vị trí của Phantom Camera: amplitude 10 ≈ lệch tối đa 1 m. Đổi mét → amplitude.
@export var amplitude_per_meter := 10.0
## Phần thời gian rung dành cho tắt dần (0–1). Còn lại rung đủ mạnh.
@export_range(0.0, 1.0) var decay_ratio := 0.7

func _ready() -> void:
	assert(emitter != null and emitter.noise != null, "CameraShaker: chưa gán emitter / noise")
	add_to_group(Constants.Groups.CAMERA_RIG)
	emitter.noise = emitter.noise.duplicate()     # không sửa resource dùng chung

## Rung camera. Đang rung mạnh hơn thì bỏ qua lệnh yếu hơn (giống CameraRig cũ).
func shake(strength: float, duration: float) -> void:
	if not TWFSettings.shake_enabled():
		return
	var amp := strength * amplitude_per_meter
	if emitter.is_emitting() and amp < emitter.noise.amplitude:
		return
	emitter.noise.amplitude = amp
	emitter.decay_time = duration * decay_ratio
	emitter.duration = maxf(duration - emitter.decay_time, 0.001)   # 0 = rung mãi, tránh
	emitter.emit()
