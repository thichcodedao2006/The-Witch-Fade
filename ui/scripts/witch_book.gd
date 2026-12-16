## Bộ điều khiển "Sổ phù thủy": mở / đóng sổ, chuyển giữa các trang kèm hiệu ứng
## lật trang 3D Realistic Curl (SubViewport 3D + PlaneMesh 56×40 bảo toàn độ dài cung
## + 2 mặt thật uFrontTex/uBackTex + bóng đổ động + hàng đợi 1 lượt bấm), tạm dừng game khi sổ mở.
## Phím mặc định không dùng Input Map (không sửa project.godot): đổi trong Inspector.
extends Control
class_name TWFWitchBook

signal opened(page_name: String)
signal closed
signal open_denied

const CURL_3D_SHADER := preload("res://ui/shaders/book_page_curl_3d.gdshader")
const STATIC_3D_SHADER := preload("res://ui/shaders/book_page_static_3d.gdshader")
const CLOSED_BOOK_TEX := preload("res://assets/ui/01_HUD/06_TuongTac/HUD_WitchBook_Closed.png")

## Kích thước SubViewport 3D trong suốt (phủ rộng gần toàn màn hình để góc trang vồng 3D không bao giờ bị cắt cạnh).
const FLIP_VIEW_SIZE := Vector2(1720.0, 1060.0)
const FLIP_CAMERA_FOV := 20.0
const BOOK_CENTER := Vector2(898.0, 542.0)

@export var key_prev: Key = KEY_Q
@export var key_next: Key = KEY_E
## Tạm dừng game (GameManager → MENU) khi sổ mở.
@export var pause_game := true
## Thời lượng hiệu ứng lật trang 3D Realistic Curl (giây).
@export var flip_duration := 0.55

## Tên tab → node trang. Thứ tự = thứ tự tab trên sổ.
@onready var pages := {
	"Túi đồ": $Inventory,
	"Kỹ năng": $Skills,
	"Nhiệm vụ": $Journal,
}
var current := ""
## Có cho mở sổ lúc này không — HudBinder gán (chặn mở đè lên giao diện shop…).
var can_open: Callable

var _capture_vp: SubViewport
var _flip_layer: Control
var _hold_frame: TextureRect

# Giàn dựng animation bay từ góc HUD ra giữa khi mở/đóng
var _dock_control: Control = null
var _trans_layer: Control
var _trans_backdrop: ColorRect
var _trans_closed_book: TextureRect
var _trans_tween: Tween
var _opening := false
var _closing := false
var _blank_page_tex: Texture2D

# Giàn dựng 3D Realistic Curl (ẩn và tắt render khi đứng yên -> 0 chi phí GPU)
var _flip_3d_display: TextureRect
var _flip_3d_vp: SubViewport
var _left_static_mat: ShaderMaterial
var _right_static_mat: ShaderMaterial
var _turning_mat: ShaderMaterial
var _turning_mesh: MeshInstance3D

var _flip_tween: Tween
var _flipping := false
var _flip_target := ""
var _queued_target := ""
var _queued_dir := 0
var _captured_page: Control = null
var _captured_index := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for page_name in pages:
		var page: Control = pages[page_name]
		page.visible = false
		if page.has_signal("tab_changed"):
			page.tab_changed.connect(_on_tab_changed)
		if page.has_signal("closed"):
			page.closed.connect(close)
	_setup_flip_rig()
	_setup_transition_rig()
	get_viewport().size_changed.connect(_fit_flip_layer)
	DialogManager.dialog_started.connect(func(_t: String) -> void: close())
	EventBus.game_state_changed.connect(_on_game_state_changed)

func set_dock_control(ctrl: Control) -> void:
	_dock_control = ctrl

## Bật / tắt badge NEW nhấp nháy trên thẻ bookmark của mọi trang trong sổ.
func set_tab_new(tab_name: String, on: bool) -> void:
	for page in pages.values():
		var bf := (page as Node).get_node_or_null("Book") as TWFBookFrame
		if bf:
			bf.set_tab_new(tab_name, on)

func _setup_transition_rig() -> void:
	_trans_layer = Control.new()
	_trans_layer.name = "BookTransitionLayer"
	_trans_layer.visible = false
	_trans_layer.z_index = 60
	_trans_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_trans_layer)

	_trans_backdrop = ColorRect.new()
	_trans_backdrop.name = "Backdrop"
	_trans_backdrop.position = Vector2(-1000.0, -1000.0)
	_trans_backdrop.size = Vector2(3920.0, 3080.0)
	_trans_backdrop.color = Color(0.0275, 0.0196, 0.0392, 0.0)
	_trans_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trans_layer.add_child(_trans_backdrop)

	_trans_closed_book = TextureRect.new()
	_trans_closed_book.name = "FlyingClosedBook"
	_trans_closed_book.size = Vector2(136.0, 136.0)
	_trans_closed_book.pivot_offset = Vector2(68.0, 68.0)
	_trans_closed_book.texture = CLOSED_BOOK_TEX
	_trans_closed_book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trans_closed_book.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_trans_closed_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trans_layer.add_child(_trans_closed_book)

	_fit_flip_layer()

func _get_dock_design_rect() -> Rect2:
	if _dock_control and is_instance_valid(_dock_control) and _dock_control.has_method("get_icon_design_rect"):
		return _dock_control.call("get_icon_design_rect", _trans_layer)
	return Rect2(1744.0, 904.0, 136.0, 136.0)

func _set_dock_visible(v: bool) -> void:
	if _dock_control and is_instance_valid(_dock_control) and _dock_control.has_method("set_docked_visible"):
		_dock_control.call("set_docked_visible", v)

func _get_blank_page_tex() -> Texture2D:
	if _blank_page_tex:
		return _blank_page_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var edge := float(x) / 63.0
			var shade := lerpf(0.84, 1.0, smoothstep(0.0, 0.25, edge))
			img.set_pixel(x, y, Color(0.82 * shade, 0.74 * shade, 0.58 * shade, 1.0))
	_blank_page_tex = ImageTexture.create_from_image(img)
	return _blank_page_tex

func _setup_flip_rig() -> void:
	# 1. SubViewport 2D chụp ảnh 2 nửa trang (trái / phải) ở độ phân giải sắc nét 1336×748
	_capture_vp = SubViewport.new()
	_capture_vp.name = "PageCaptureViewport"
	_capture_vp.size = Vector2i(int(TWFBookFrame.PAGE_RECT.size.x), int(TWFBookFrame.PAGE_RECT.size.y))
	_capture_vp.transparent_bg = true
	_capture_vp.disable_3d = true
	_capture_vp.gui_disable_input = true
	_capture_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_capture_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(_capture_vp)

	# 2. SubViewport 3D tách biệt (own_world_3d + Linear tonemap) dựng 2 trang tĩnh + tờ giấy lật 56×40
	var page_h: float = 2.0 * (TWFBookFrame.PAGE_RECT.size.y / TWFBookFrame.PAGE_RECT.size.x)
	var vis_h: float = page_h * (FLIP_VIEW_SIZE.y / TWFBookFrame.PAGE_RECT.size.y)
	var cam_y: float = (vis_h * 0.5) / tan(deg_to_rad(FLIP_CAMERA_FOV * 0.5))

	_flip_3d_vp = SubViewport.new()
	_flip_3d_vp.name = "BookFlip3DViewport"
	_flip_3d_vp.size = Vector2i(int(FLIP_VIEW_SIZE.x), int(FLIP_VIEW_SIZE.y))
	_flip_3d_vp.transparent_bg = true
	_flip_3d_vp.own_world_3d = true
	_flip_3d_vp.gui_disable_input = true
	_flip_3d_vp.msaa_3d = Viewport.MSAA_4X
	_flip_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_flip_3d_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_flip_3d_vp.add_child(world_env)

	var cam := Camera3D.new()
	cam.name = "FlipCamera"
	cam.fov = FLIP_CAMERA_FOV
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.05
	cam.far = 20.0
	_flip_3d_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, cam_y, 0.0), Vector3.ZERO, Vector3(0.0, 0.0, -1.0))

	# Trang tĩnh bên trái
	var left_plane := PlaneMesh.new()
	left_plane.size = Vector2(1.0, page_h)
	left_plane.subdivide_width = 24
	left_plane.subdivide_depth = 4
	_left_static_mat = ShaderMaterial.new()
	_left_static_mat.shader = STATIC_3D_SHADER
	_left_static_mat.set_shader_parameter("u_side", -1.0)
	var left_mi := MeshInstance3D.new()
	left_mi.name = "LeftStaticPage"
	left_mi.mesh = left_plane
	left_mi.material_override = _left_static_mat
	left_mi.position = Vector3(-0.5, 0.0, 0.0)
	_flip_3d_vp.add_child(left_mi)

	# Trang tĩnh bên phải
	var right_plane := PlaneMesh.new()
	right_plane.size = Vector2(1.0, page_h)
	right_plane.subdivide_width = 24
	right_plane.subdivide_depth = 4
	_right_static_mat = ShaderMaterial.new()
	_right_static_mat.shader = STATIC_3D_SHADER
	_right_static_mat.set_shader_parameter("u_side", 1.0)
	var right_mi := MeshInstance3D.new()
	right_mi.name = "RightStaticPage"
	right_mi.mesh = right_plane
	right_mi.material_override = _right_static_mat
	right_mi.position = Vector3(0.5, 0.0, 0.0)
	_flip_3d_vp.add_child(right_mi)

	# Tờ giấy đang lật Realistic Curl (56×40 subdivision, bản lề tại gáy x = 0.0)
	var turn_plane := PlaneMesh.new()
	turn_plane.size = Vector2(1.0, page_h)
	turn_plane.subdivide_width = 56
	turn_plane.subdivide_depth = 40
	_turning_mat = ShaderMaterial.new()
	_turning_mat.shader = CURL_3D_SHADER
	_turning_mat.set_shader_parameter("u_page_height", page_h)
	_turning_mesh = MeshInstance3D.new()
	_turning_mesh.name = "TurningPage"
	_turning_mesh.mesh = turn_plane
	_turning_mesh.material_override = _turning_mat
	_turning_mesh.extra_cull_margin = 5.0
	_flip_3d_vp.add_child(_turning_mesh)

	# 3. Lớp hiển thị chồng đúng tâm PAGE_RECT (mở rộng ra ngoài mép bìa để không cắt góc cong)
	_flip_layer = Control.new()
	_flip_layer.name = "PageFlipLayer"
	_flip_layer.visible = false
	_flip_layer.z_index = 50
	_flip_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flip_layer)

	_hold_frame = TextureRect.new()
	_hold_frame.name = "HoldFrame"
	_hold_frame.visible = false
	_hold_frame.position = Vector2.ZERO
	_hold_frame.size = TWFUI.SCREEN
	_hold_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hold_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_hold_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flip_layer.add_child(_hold_frame)

	var page_center := TWFBookFrame.PAGE_RECT.get_center()
	_flip_3d_display = TextureRect.new()
	_flip_3d_display.name = "Flip3DDisplay"
	_flip_3d_display.visible = false
	_flip_3d_display.position = page_center - FLIP_VIEW_SIZE * 0.5
	_flip_3d_display.size = FLIP_VIEW_SIZE
	_flip_3d_display.texture = _flip_3d_vp.get_texture()
	_flip_3d_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flip_3d_display.stretch_mode = TextureRect.STRETCH_SCALE
	_flip_3d_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flip_layer.add_child(_flip_3d_display)

	_fit_flip_layer()

func _fit_flip_layer() -> void:
	var scr := TWFUI.screen_size(self)
	if _flip_layer and is_instance_valid(_flip_layer):
		TWFUI.fit_control_centered(_flip_layer, scr)
		# Ảnh chụp màn hình có kích thước = cả cửa sổ → HoldFrame phải phủ kín cả cửa sổ,
		# không phải chỉ khung 1920×1080 (nếu không ảnh bị nén ngang khi màn hình khác 16:9).
		if _hold_frame and is_instance_valid(_hold_frame):
			var s := _flip_layer.scale.x
			_hold_frame.position = -_flip_layer.position / s
			_hold_frame.size = scr / s
	if _trans_layer and is_instance_valid(_trans_layer):
		TWFUI.fit_control_centered(_trans_layer, scr)
	# Mốc focus của tutorial: căn giữa y như các trang sổ (fit_control_centered).
	# Mốc được vẽ trong editor ở khung 480×270 = trang scale 0.25.
	var fp := get_node_or_null("FocusPoint") as Control
	if fp:
		var fs: float = minf(scr.x / TWFUI.SCREEN.x, scr.y / TWFUI.SCREEN.y)
		fp.scale = Vector2.ONE * (fs / 0.25)
		fp.position = ((scr - TWFUI.SCREEN * fs) * 0.5).floor()

func is_open() -> bool:
	return visible

## Đang hội thoại / cutscene: không cho mở sổ (chặn ngay tại sổ, không phụ thuộc can_open).
func _blocked_by_story() -> bool:
	return DialogManager.is_running() or CutsceneDirector.is_playing()

func open(page_name: String) -> void:
	if not visible:
		if _blocked_by_story():
			return
		if can_open.is_valid() and not bool(can_open.call()):
			open_denied.emit()
			return
	if not pages.has(page_name):
		push_warning("TWFWitchBook: không có trang '%s'" % page_name)
		return
	if _closing:
		_cancel_transition()
	var was_open := visible and not _opening
	if not visible and pause_game:
		GameManager.set_state(Constants.GameState.MENU)
	visible = true
	_sync_close_hints()
	if was_open and current != "" and current != page_name:
		_request_flip(page_name, 0)
		opened.emit(page_name)
	else:
		_cancel_flip()
		_play_open_sequence(page_name)
		opened.emit(page_name)

## Lưới an toàn: sổ đang mở mà có chỗ khác set PLAYING (bỏ pause) thì dừng thế giới lại.
func _on_game_state_changed(_old: Constants.GameState, new_state: Constants.GameState) -> void:
	if pause_game and visible and not _closing and new_state == Constants.GameState.PLAYING:
		GameManager.set_state.call_deferred(Constants.GameState.MENU)

## Dòng hướng dẫn chân trang: "<phím mở sổ>|Đóng" theo phím đang gán (mặc định Tab).
func _sync_close_hints() -> void:
	var key := TWFSkillSlot.key_label(&"open_book")
	if key == "":
		key = "Tab"
	for p in pages.values():
		for f in (p as Node).find_children("*", "TWFBookFrame", true, false):
			var frame := f as TWFBookFrame
			var h := frame.hints.duplicate()
			if h.size() > 0 and h[0].ends_with("|Đóng"):
				h[0] = "%s|Đóng" % key
				frame.hints = h

func close() -> void:
	if not visible or _closing:
		return
	_cancel_flip()
	_play_close_sequence()

func _play_open_sequence(page_name: String) -> void:
	_cancel_transition()
	_opening = true
	for p in pages.values():
		p.visible = false
	_set_dock_visible(false)

	_fit_flip_layer()
	var dock_rect := _get_dock_design_rect()
	var start_pos := dock_rect.get_center() - _trans_closed_book.size * 0.5
	var end_pos := BOOK_CENTER - _trans_closed_book.size * 0.5

	_trans_closed_book.position = start_pos
	_trans_closed_book.scale = Vector2.ONE
	_trans_closed_book.rotation_degrees = -8.0
	_trans_closed_book.modulate = Color.WHITE
	_trans_closed_book.visible = true
	_trans_backdrop.color.a = 0.0
	_trans_layer.visible = true
	
	#Phát tiếng lật sách
	AudioManager.play_ui(&"ui_paper_flip")
	# Bay từ góc dưới-phải ra giữa theo đường cong nhẹ + phóng to (0.28s)
	_trans_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_trans_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_trans_tween.tween_property(_trans_backdrop, "color:a", 0.72, 0.26)
	_trans_tween.tween_method(
		func(t: float):
			var p := start_pos.lerp(end_pos, t)
			p.y -= sin(t * PI) * 85.0
			_trans_closed_book.position = p,
		0.0, 1.0, 0.28
	)
	_trans_tween.tween_property(_trans_closed_book, "scale", Vector2.ONE * 3.6, 0.28)
	_trans_tween.tween_property(_trans_closed_book, "rotation_degrees", 0.0, 0.28)

	# Song song lúc sách đang bay: chụp sẵn trang đích ở độ phân giải sắc nét
	var to_page: Control = pages[page_name]
	var to_halves := await _capture_page_halves(to_page)
	if _trans_tween and is_instance_valid(_trans_tween) and _trans_tween.is_running():
		await _trans_tween.finished
	if not _opening or not visible:
		return

	# Mở bung bìa sách ra và lật 1 trang 3D Realistic Curl vào trang đích (~0.36s)
	_show(page_name)
	var page: Control = pages[page_name]
	var book_node := page.get_node_or_null("Book") as Control
	var base_scale := page.scale
	page.pivot_offset = BOOK_CENTER
	page.scale = Vector2(base_scale.x * 0.45, base_scale.y * 0.88)
	page.modulate.a = 0.0
	if book_node:
		book_node.modulate.a = 1.0

	var open_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	open_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	open_tw.tween_property(_trans_closed_book, "modulate:a", 0.0, 0.12)
	open_tw.tween_property(_trans_closed_book, "scale", Vector2(5.2, 4.2), 0.12)
	open_tw.tween_property(page, "scale", base_scale, 0.16)
	open_tw.tween_property(page, "modulate:a", 1.0, 0.12)
	_trans_tween = open_tw
	await open_tw.finished
	if not _opening or not visible:
		return

	_trans_layer.visible = false
	_opening = false
	page.pivot_offset = Vector2.ZERO
	TWFUI.fit_control_centered(page, TWFUI.screen_size(page))

	# Chạy tiếp 1 nhịp lật trang 3D Realistic Curl nhanh để mở vào trang đích
	if not to_halves.is_empty():
		var blank := _get_blank_page_tex()
		_flipping = true
		_flip_target = page_name
		_left_static_mat.set_shader_parameter("u_tex", blank)
		_right_static_mat.set_shader_parameter("u_tex", to_halves[1])
		_turning_mat.set_shader_parameter("u_front_tex", blank)
		_turning_mat.set_shader_parameter("u_back_tex", to_halves[0])
		_set_flip_progress(0.0, 1.0)
		_flip_3d_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		if not _flipping or not visible:
			return
		_flip_3d_display.visible = true
		_flip_layer.visible = true
		_flip_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_flip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_flip_tween.tween_method(
			func(v: float): _set_flip_progress(v, 1.0),
			0.0, 1.0, 0.34
		)
		_flip_tween.finished.connect(_on_flip_finished, CONNECT_ONE_SHOT)

func _play_close_sequence() -> void:
	_cancel_transition()
	_closing = true
	_fit_flip_layer()

	var dock_rect := _get_dock_design_rect()
	var end_pos := dock_rect.get_center() - _trans_closed_book.size * 0.5
	var start_pos := BOOK_CENTER - _trans_closed_book.size * 0.5

	_trans_closed_book.position = start_pos
	_trans_closed_book.scale = Vector2.ONE * 3.8
	_trans_closed_book.rotation_degrees = 0.0
	_trans_closed_book.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_trans_closed_book.visible = true
	_trans_backdrop.color.a = 0.72
	_trans_layer.visible = true
	
	#Phát tiếng
	AudioManager.play_ui(&"ui_close_book")
	var page: Control = pages.get(current)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if page:
		page.pivot_offset = BOOK_CENTER
		tw.tween_property(page, "scale", Vector2(page.scale.x * 0.35, page.scale.y * 0.72), 0.14)
		tw.tween_property(page, "modulate:a", 0.0, 0.14)
	tw.tween_property(_trans_closed_book, "modulate:a", 1.0, 0.12)
	tw.tween_property(_trans_backdrop, "color:a", 0.0, 0.32)
	tw.tween_method(
		func(t: float):
			var p := start_pos.lerp(end_pos, t)
			p.y -= sin(t * PI) * 65.0
			_trans_closed_book.position = p,
		0.0, 1.0, 0.34
	)
	tw.tween_property(_trans_closed_book, "scale", Vector2.ONE, 0.34)
	tw.tween_property(_trans_closed_book, "rotation_degrees", -8.0, 0.34)
	_trans_tween = tw
	await tw.finished
	if not _closing:
		return

	_finish_close_immediate()

func _finish_close_immediate() -> void:
	_closing = false
	_opening = false
	if _trans_layer:
		_trans_layer.visible = false
	for p in pages.values():
		p.visible = false
		p.modulate.a = 1.0
		p.pivot_offset = Vector2.ZERO
		TWFUI.fit_control_centered(p, TWFUI.screen_size(p))
	_set_dock_visible(true)
	visible = false
	current = ""
	if pause_game and GameManager.state == Constants.GameState.MENU:
		GameManager.set_state(Constants.GameState.PLAYING)
	closed.emit()

func _cancel_transition() -> void:
	if _trans_tween and is_instance_valid(_trans_tween):
		_trans_tween.kill()
	_trans_tween = null
	_opening = false
	_closing = false
	if _trans_layer:
		_trans_layer.visible = false
	for p in pages.values():
		p.modulate.a = 1.0
		p.pivot_offset = Vector2.ZERO
		TWFUI.fit_control_centered(p, TWFUI.screen_size(p))

func toggle(page_name: String) -> void:
	if visible and current == page_name:
		close()
	else:
		open(page_name)

func _show(page_name: String) -> void:
	for n in pages:
		pages[n].visible = n == page_name
	current = page_name

func _step(dir: int) -> void:
	var names: Array = pages.keys()
	var base_name := _flip_target if (_flipping and _flip_target != "") else current
	var i := names.find(base_name)
	var target: String = names[wrapi(i + dir, 0, names.size())]
	if target != base_name:
		_request_flip(target, dir)

func _on_tab_changed(tab_name: String) -> void:
	if pages.has(tab_name):
		_request_flip(tab_name, 0)

## Yêu cầu lật trang: nếu đang lật thì đưa vào hàng đợi 1 lượt (1-slot Turn Queue).
func _request_flip(target_name: String, forced_dir: int) -> void:
	if not pages.has(target_name):
		return
	if _flipping:
		if target_name != _flip_target:
			_queued_target = target_name
			_queued_dir = forced_dir
		return
	if target_name == current:
		return
	_flip_to(target_name, forced_dir)

func _flip_to(target_name: String, forced_dir: int) -> void:
	if _flipping or not pages.has(target_name) or target_name == current:
		return
	var from_page: Control = pages.get(current)
	var to_page: Control = pages.get(target_name)
	if from_page == null or to_page == null or flip_duration <= 0.0:
		_show(target_name)
		return

	var names: Array = pages.keys()
	var dir := float(forced_dir)
	if forced_dir == 0:
		dir = 1.0 if names.find(target_name) > names.find(current) else -1.0

	_flipping = true
	_flip_target = target_name
	_hide_page_tooltip(from_page)
	_hide_page_tooltip(to_page)

	# 1. Chụp 2 nửa trang đích (trái / phải) trong SubViewport 2D (trang hiện tại vẫn hiển thị -> không chớp)
	var to_halves := await _capture_page_halves(to_page)
	if not _flipping or not visible:
		return

	# 2. Giữ khung hình hiện tại đúng 1 nhịp trong khi chụp 2 nửa trang nguồn ở độ phân giải sắc nét
	_fit_flip_layer()
	var screen_img := get_viewport().get_texture().get_image()
	if screen_img:
		_hold_frame.texture = ImageTexture.create_from_image(screen_img)
		_hold_frame.visible = true
	_flip_3d_display.visible = false
	_flip_layer.visible = true

	var from_halves := await _capture_page_halves(from_page)
	if not _flipping or not visible:
		return

	if from_halves.is_empty() or to_halves.is_empty():
		_cancel_flip()
		_show(target_name)
		return

	var old_left: Texture2D = from_halves[0]
	var old_right: Texture2D = from_halves[1]
	var new_left: Texture2D = to_halves[0]
	var new_right: Texture2D = to_halves[1]

	# 3. Gán texture theo đúng vòng đời 2 mặt Realistic Curl (Three.js Mode B)
	if dir > 0.0:
		# Lật tới (phải -> trái): mặt trước = phải cũ, mặt sau = trái mới, nền phải = phải mới lộ dần
		_left_static_mat.set_shader_parameter("u_tex", old_left)
		_right_static_mat.set_shader_parameter("u_tex", new_right)
		_turning_mat.set_shader_parameter("u_front_tex", old_right)
		_turning_mat.set_shader_parameter("u_back_tex", new_left)
	else:
		# Lật lùi (trái -> phải): mặt trước = trái cũ, mặt sau = phải mới, nền trái = trái mới lộ dần
		_left_static_mat.set_shader_parameter("u_tex", new_left)
		_right_static_mat.set_shader_parameter("u_tex", old_right)
		_turning_mat.set_shader_parameter("u_front_tex", old_left)
		_turning_mat.set_shader_parameter("u_back_tex", new_right)

	_set_flip_progress(0.0, dir)
	_flip_3d_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	# Chờ 1 frame để SubViewport 3D render xong frame đầu tiên ở progress = 0.0 trước khi hiện
	await RenderingServer.frame_post_draw
	if not _flipping or not visible:
		return

	# 4. Đưa trang đích ra nền (bìa da, tiêu đề, bookmark màu mới đã sáng sẵn) và phát hoạt ảnh 3D
	_show(target_name)
	_hold_frame.visible = false
	_flip_3d_display.visible = true
	_flip_layer.visible = true

	AudioManager.play_ui(&"ui_paper_flip")
	_flip_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_flip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flip_tween.tween_method(
		func(v: float): _set_flip_progress(v, dir),
		0.0, 1.0, flip_duration
	)
	_flip_tween.finished.connect(_on_flip_finished, CONNECT_ONE_SHOT)

func _set_flip_progress(p: float, dir: float) -> void:
	_turning_mat.set_shader_parameter("u_progress", p)
	_turning_mat.set_shader_parameter("u_dir", dir)
	_left_static_mat.set_shader_parameter("u_progress", p)
	_left_static_mat.set_shader_parameter("u_dir", dir)
	_right_static_mat.set_shader_parameter("u_progress", p)
	_right_static_mat.set_shader_parameter("u_dir", dir)

func _on_flip_finished() -> void:
	_flipping = false
	_flip_target = ""
	_flip_tween = null
	if _flip_3d_vp:
		_flip_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _flip_layer:
		_flip_layer.visible = false
		_hold_frame.visible = false
		_flip_3d_display.visible = false

	# Thực thi lượt đã xếp hàng trong 1-slot Turn Queue (nếu có)
	if _queued_target != "":
		var next_target := _queued_target
		var next_dir := _queued_dir
		_queued_target = ""
		_queued_dir = 0
		if next_target != current and visible:
			_flip_to(next_target, next_dir)

func _cancel_flip() -> void:
	if _flip_tween and is_instance_valid(_flip_tween):
		_flip_tween.kill()
	_flip_tween = null
	_flipping = false
	_flip_target = ""
	_queued_target = ""
	_queued_dir = 0
	_restore_captured_page()
	if _flip_3d_vp:
		_flip_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _flip_layer:
		_flip_layer.visible = false
		_hold_frame.visible = false
		_flip_3d_display.visible = false

## Chụp toàn bộ vùng trang giấy và tách thành [left_tex, right_tex] sắc nét (668×748 mỗi nửa).
func _capture_page_halves(page: Control) -> Array:
	if page == null or not is_instance_valid(page) or _capture_vp == null:
		return []
	var was_visible := page.visible
	_captured_page = page
	_captured_index = page.get_index()

	page.set_block_signals(true)
	page.reparent(_capture_vp, false)
	page.set_block_signals(false)
	page.scale = Vector2.ONE
	page.position = -TWFBookFrame.PAGE_RECT.position
	page.visible = true
	_hide_page_tooltip(page)

	# Chờ 2 frame để Binder đổ dữ liệu & SubViewport cong bên trong vẽ hoàn chỉnh
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_capture_vp) or not is_instance_valid(page):
		return []

	_capture_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw

	var out: Array = []
	if is_instance_valid(_capture_vp):
		var img := _capture_vp.get_texture().get_image()
		if img and not img.is_empty():
			var half_w := img.get_width() / 2
			var h := img.get_height()
			var left_img := img.get_region(Rect2i(0, 0, half_w, h))
			var right_img := img.get_region(Rect2i(half_w, 0, img.get_width() - half_w, h))
			out = [
				ImageTexture.create_from_image(left_img),
				ImageTexture.create_from_image(right_img),
			]

	_restore_captured_page()
	if is_instance_valid(page):
		page.visible = was_visible
	return out

func _restore_captured_page() -> void:
	if _captured_page == null or not is_instance_valid(_captured_page):
		_captured_page = null
		return
	var p := _captured_page
	_captured_page = null
	if p.get_parent() != self:
		p.set_block_signals(true)
		p.reparent(self, false)
		move_child(p, mini(_captured_index, get_child_count() - 1))
		p.set_block_signals(false)
	TWFUI.fit_control_centered(p, TWFUI.screen_size(p))

func _hide_page_tooltip(page: Control) -> void:
	var tt := page.get_node_or_null("Tooltip") as Control
	if tt:
		tt.visible = false

## Đóng sổ bằng phím open_book bắt ở _input: khi sổ mở, Tab (ui_focus_next) bị nút đang focus
## nuốt trước _unhandled_input nên không đóng được.
func _input(e: InputEvent) -> void:
	if visible and not e.is_echo() and e.is_action_pressed(&"open_book"):
		close()
		get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	# Esc không đóng sổ (Esc dành cho Cài đặt): Tab (open_book) vừa mở vừa đóng.
	if e.is_echo():
		return
	if not visible and _blocked_by_story():
		return
	# Phím mở Sổ là action (mặc định Tab, đổi được trong Cài đặt → Điều khiển). Luôn mở trang Túi đồ.
	if e.is_action_pressed(&"open_book"):
		if visible:
			close()
		else:
			open("Túi đồ")
		get_viewport().set_input_as_handled()
		return
	var k := e as InputEventKey
	if k == null or not k.pressed:
		return
	var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	var handled := true
	if visible and not _opening and not _closing and code == key_prev:
		_step(-1)
	elif visible and not _opening and not _closing and code == key_next:
		_step(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
