class_name LetterboxStep
extends CutsceneStep

## Dải đen bay vào (bars_in = true) hoặc bay ra (false).
@export var bars_in := true
@export_range(0.0, 0.3, 0.01) var ratio := 0.12
@export var duration := 0.6
@export var wait := true

func run() -> void:
	var lb := CutsceneDirector.get_node_or_null("Letterbox") as Letterbox
	if lb == null:
		lb = Letterbox.new()
		lb.name = "Letterbox"
		CutsceneDirector.add_child(lb)
	if bars_in:
		if wait: await lb.show_bars(ratio, duration)
		else: lb.show_bars(ratio, duration)
	else:
		if wait: await lb.hide_bars(duration)
		else: lb.hide_bars(duration)
