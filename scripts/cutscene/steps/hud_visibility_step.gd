class_name HudVisibilityStep
extends CutsceneStep

## Ẩn / hiện phần HUD gameplay (máu, minimap, ô skill…). Chỉ banner khu vực / nhiệm vụ còn hiện;
## bảng nhiệm vụ và toast do TWFHud tự ẩn suốt cutscene, bước này không bật lại được.
@export var hud_visible := false
## 0 = đổi ngay.
@export var duration := 0.4
@export var wait := false

func run() -> void:
	# CutsceneDirector quản lý ẩn/hiện HUD tập trung: không bật HUD sớm giữa lúc cutscene đang chạy.
	if hud_visible and CutsceneDirector.is_hud_hidden():
		return
	var hud := _find_hud()
	if hud == null:
		push_warning("%s: không tìm thấy HUD" % name)
		return
	hud.set_gameplay_hud_hidden(not hud_visible, duration)
	if wait and duration > 0.0:
		await get_tree().create_timer(duration).timeout


func _find_hud() -> TWFHud:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n is TWFHud:
			return n
	return null
