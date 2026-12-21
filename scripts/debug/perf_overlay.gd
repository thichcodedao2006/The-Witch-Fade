extends CanvasLayer
## Overlay đo hiệu năng. Bật / tắt bằng F9. Dùng để so bản PC và bản web. GameManager gắn sẵn.
## "VRAM tex" của Godot cao hơn VRAM thật khoảng 4/3 lần (đối chiếu với nvidia-smi).

var _label: Label

func _ready() -> void:
	layer = 128
	_label = Label.new()
	_label.position = Vector2(8, 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím debug
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		visible = not visible

func _process(_delta: float) -> void:
	if not visible:
		return
	var P := Performance
	_label.text = "FPS: %d\nCPU frame: %.1f ms\nPhysics: %.1f ms\nDraw calls: %d\nObjects: %d\nPrimitives: %d\nVRAM tex: %.0f MB\nRAM: %.0f MB" % [
		P.get_monitor(P.TIME_FPS),
		P.get_monitor(P.TIME_PROCESS) * 1000.0,
		P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0,
		P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME),
		P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		P.get_monitor(P.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		P.get_monitor(P.MEMORY_STATIC) / 1048576.0,
	]
