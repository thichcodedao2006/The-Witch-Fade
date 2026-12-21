class_name SummonCircleStep
extends CutsceneStep

## Mở / đóng vòng triệu hồi dưới chân Player. OPEN và CLOSE dùng chung circle_id.
enum Mode { OPEN, CLOSE }
const META_PREFIX := "_summon_circle_"
## Chân nằm dưới tâm ô 56 px (mọi sheet new_witch: y = 136 trong ô gốc 160). Tính từ tâm vì sheet 8-bit đã cắt
## viền quanh tâm ô, chiều cao ảnh không còn là 160.
const FEET_BELOW_CENTER := 56.0

@export var mode := Mode.OPEN
@export var circle_id := "opening"
@export var radius := 1.6
@export var color := Color(0.62, 0.42, 1.0)
@export var duration := 0.8
@export var wait := true
## Âm thanh phát lúc vòng mở / đóng (tuỳ chọn), qua bus "SFX".
@export var sound: AudioStream
@export_range(-40, 12) var sound_volume_db := 0.0

func run() -> void:
	var key := META_PREFIX + circle_id
	_play_sound()
	if mode == Mode.OPEN:
		var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
		if p == null:
			push_warning("%s: không tìm thấy Player" % name)
			return
		var c := SummonCircle.new()
		c.radius = radius
		c.color = color
		get_tree().current_scene.add_child(c)
		c.global_position = _visual_feet(p)
		CutsceneDirector.set_meta(key, c)
		if wait: await c.open(duration)
		else: c.open(duration)
	else:
		if not CutsceneDirector.has_meta(key):
			return
		var c = CutsceneDirector.get_meta(key)
		CutsceneDirector.remove_meta(key)
		if not is_instance_valid(c):
			return
		if wait: await c.close(duration)
		else: c.close(duration)

## Vị trí chân như người chơi THẤY trên màn hình. Sprite3D của Player đặt lệch khỏi gốc node
## (z = 0.82), nên lấy điểm chân trên sprite rồi chiếu theo tia nhìn camera xuống mặt đất.
func _visual_feet(p: Node3D) -> Vector3:
	var spr := p.get_node_or_null("Sprite3D") as Sprite3D
	var cam := get_viewport().get_camera_3d()
	if spr == null or cam == null:
		return p.global_position
	# Chân so với tâm sprite (Sprite3D centered), đơn vị pixel, trục y hướng lên.
	var feet_px := spr.offset.y - FEET_BELOW_CENTER
	var up := cam.global_basis.y.normalized()        # billboard: sprite luôn quay theo camera
	var feet := spr.global_position + up * feet_px * spr.pixel_size * spr.global_basis.y.length()
	# Đi dọc tia nhìn của camera tới mặt phẳng ngang qua chân Player.
	var fwd := -cam.global_basis.z.normalized()
	if absf(fwd.y) < 0.01:
		return p.global_position
	return feet + fwd * ((p.global_position.y - feet.y) / fwd.y)

## Phát một lần rồi tự xoá. Gắn vào current_scene để tiếng không bị cắt khi vòng bị gỡ.
func _play_sound() -> void:
	if sound == null:
		return
	var a := AudioStreamPlayer.new()
	a.stream = sound
	a.volume_db = sound_volume_db
	a.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	get_tree().current_scene.add_child(a)
	a.finished.connect(a.queue_free)
	a.play()
