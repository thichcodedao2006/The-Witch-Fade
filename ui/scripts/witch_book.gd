## Bộ điều khiển "Sổ phù thủy": mở / đóng sổ, chuyển giữa các trang kèm hiệu ứng
## lật trang 3D Realistic Curl (SubViewport 3D + PlaneMesh 56×40 bảo toàn độ dài cung
## + 2 mặt thật uFrontTex/uBackTex + bóng đổ động + hàng đợi 1 lượt bấm), tạm dừng game khi sổ mở.
## Phím mặc định không dùng Input Map (không sửa project.godot): đổi trong Inspector.
extends Control
class_name TWFWitchBook

signal opened(page_name: String)
signal closed

const CURL_3D_SHADER := preload("res://ui/shaders/book_page_curl_3d.gdshader")
const STATIC_3D_SHADER := preload("res://ui/shaders/book_page_static_3d.gdshader")

## Kích thước SubViewport 3D trong suốt (phủ rộng gần toàn màn hình để góc trang vồng 3D không bao giờ bị cắt cạnh).
const FLIP_VIEW_SIZE := Vector2(1720.0, 1060.0)
const FLIP_CAMERA_FOV := 20.0

@export var key_inventory: Key = KEY_I
@export var key_skills: Key = KEY_K
@export var key_journal: Key = KEY_J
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

var _capture_vp: SubViewport
var _flip_layer: Control
var _hold_frame: TextureRect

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
	get_viewport().size_changed.connect(_fit_flip_layer)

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
	if _flip_layer and is_instance_valid(_flip_layer):
		TWFUI.fit_control(_flip_layer, TWFUI.screen_size(self))

func is_open() -> bool:
	return visible

func open(page_name: String) -> void:
	if not pages.has(page_name):
		push_warning("TWFWitchBook: không có trang '%s'" % page_name)
		return
	var was_open := visible
	if not visible and pause_game:
		GameManager.set_state(Constants.GameState.MENU)
	visible = true
	if was_open and current != "" and current != page_name:
		_request_flip(page_name, 0)
	else:
		_cancel_flip()
		_show(page_name)
	opened.emit(page_name)

func close() -> void:
	if not visible:
		return
	_cancel_flip()
	for p in pages.values():
		p.visible = false
	visible = false
	current = ""
	if pause_game and GameManager.state == Constants.GameState.MENU:
		GameManager.set_state(Constants.GameState.PLAYING)
	closed.emit()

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
	TWFUI.fit_control(p, TWFUI.screen_size(p))

func _hide_page_tooltip(page: Control) -> void:
	var tt := page.get_node_or_null("Tooltip") as Control
	if tt:
		tt.visible = false

func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	var handled := true
	if code == key_inventory:
		toggle("Túi đồ")
	elif code == key_skills:
		toggle("Kỹ năng")
	elif code == key_journal:
		toggle("Nhiệm vụ")
	elif visible and code == key_prev:
		_step(-1)
	elif visible and code == key_next:
		_step(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
