class_name HudVisibilityStep
extends CutsceneStep

## Ẩn / hiện HUD gameplay bằng cách mờ dần node Root.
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
	var root := hud.get_node_or_null("Root") as CanvasItem
	var target_alpha := 1.0 if hud_visible else 0.0
	if root == null or duration <= 0.0:
		if root:
			root.modulate.a = target_alpha
		hud.visible = hud_visible
		return
	hud.visible = true
	var tw := hud.create_tween()
	tw.tween_property(root, "modulate:a", target_alpha, duration)
	if not hud_visible:
		tw.tween_callback(func(): hud.visible = false)
	if wait:
		await tw.finished

func _find_hud() -> TWFHud:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n is TWFHud:
			return n
	return null
