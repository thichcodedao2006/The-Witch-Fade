class_name CameraSweepStep
extends CutsceneStep

## Lia nhanh từ góc máy cutscene đang bật (vd. WaterCamera) về camera bám người chơi.
## Dùng tween riêng cho cú lia này, không đổi tween_resource mặc định của PlayerPCamera,
## nên các cutscene khác trả camera vẫn mượt như cũ.

@export var duration := 1.0
@export var transition: PhantomCameraTween.TransitionType = PhantomCameraTween.TransitionType.EXPO
@export var ease_type: PhantomCameraTween.EaseType = PhantomCameraTween.EaseType.EASE_IN_OUT
## PlayerPCamera trong map (cùng đường dẫn GameManager._snap_camera_to_player dùng).
@export var player_pcam_path := NodePath("GameCamera/PlayerPCamera")

func run() -> void:
	var pc := get_tree().current_scene.get_node_or_null(player_pcam_path) as PhantomCamera3D
	if pc == null:
		push_warning("%s: không tìm thấy %s, trả camera với tween mặc định" % [name, player_pcam_path])
		await CutsceneDirector.release_camera()
		return
	var old := pc.tween_resource
	var sweep := PhantomCameraTween.new()
	sweep.duration = duration
	sweep.transition = transition
	sweep.ease = ease_type
	pc.tween_resource = sweep               # đặt trước khi đổi priority: host đọc tween lúc chuyển camera
	await CutsceneDirector.release_camera()  # chờ đúng duration của cú lia
	pc.tween_resource = old
