class_name StoryBook
extends CanvasLayer

## Sân khấu "Sổ chuyện": bàn gỗ + cuốn sách mở ra, trang trái/phải là tranh minh hoạ (rối giấy) hoặc chữ.
## Một cutscene chỉ có một StoryBook (StoryBookStep SHOW tạo ra, HIDE xoá đi). Các step khác lấy qua StoryBook.active.
## Toạ độ thiết kế 1920×1080 (TWFUI.fit_control), gốc Book = giữa gáy sách, sách nền 1500×860.

signal advance_pressed

enum Side { LEFT, RIGHT }
enum Frame { ROYAL, WREATH, WOODCUT }
enum Focus { COVER, SPREAD, LEFT, RIGHT }

static var active: StoryBook = null

const PAGE_SCALE := 0.5                       ## trang vẽ ở 1336×1496 (2× của 668×748)
const PAGE_POS := {Side.LEFT: Vector2(-668, -394), Side.RIGHT: Vector2(0, -394)}
const PARCHMENT := {Side.LEFT: Rect2(80, 36, 668, 748), Side.RIGHT: Rect2(748, 36, 668, 748)}
const FOCUS_ZOOM := {Focus.COVER: 1.0, Focus.SPREAD: 1.16, Focus.LEFT: 1.27, Focus.RIGHT: 1.27}
const FOCUS_POINT := {Focus.COVER: Vector2(0, 0), Focus.SPREAD: Vector2(0, 0), Focus.LEFT: Vector2(-300, 0), Focus.RIGHT: Vector2(300, 0)}

@export var base_texture: Texture2D
@export var art_page_scene: PackedScene
@export var text_page_scene: PackedScene
@export_group("Âm thanh")
@export var land_sound: AudioStream
@export var flip_sound: AudioStream
@export var quill_sound: AudioStream

@onready var screen: Control = $Screen
@onready var stage: Node2D = $Screen/Stage
@onready var book: Node2D = $Screen/Stage/Book
@onready var base_l: Sprite2D = $Screen/Stage/Book/BaseL
@onready var holder_l: Node2D = $Screen/Stage/Book/PageL
@onready var holder_r: Node2D = $Screen/Stage/Book/PageR
@onready var turn_root: Node2D = $Screen/Stage/Book/Turn
@onready var cover: Node2D = $Screen/Stage/Book/Cover
@onready var cover_front: Sprite2D = $Screen/Stage/Book/Cover/Front
@onready var cover_inner: Sprite2D = $Screen/Stage/Book/Cover/Inner
@onready var music: AudioStreamPlayer = $Music
@onready var ambience: AudioStreamPlayer = $Ambience
@onready var quill: AudioStreamPlayer = $Quill

var is_open := false
## Đã bị bỏ qua (cutscene skip): ẩn hẳn, mọi tiếng phát sau đó đều câm. Bước đang chạy dở vẫn chạy nốt an toàn.
var muted := false
var _pages := {Side.LEFT: null, Side.RIGHT: null}
var _focus_tween: Tween
const CAM_ARC := 0.05        ## độ lùi máy giữa đường khi lia xa
const CAM_DRIFT := 4.0       ## biên độ trôi (px thiết kế)
const CAM_TILT := 0.18       ## biên độ nghiêng (độ)
var _cam_z := 1.0
var _cam_p := Vector2.ZERO
var _cam_time := 0.0
var _from_z := 1.0
var _to_z := 1.0
var _from_p := Vector2.ZERO
var _to_p := Vector2.ZERO
var _arc := 0.0

func _ready() -> void:
	active = self
	TWFUI.fit_control(screen, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func(): TWFUI.fit_control(screen, TWFUI.screen_size(self)))
	quill.stream = quill_sound
	set_closed()

func _exit_tree() -> void:
	if active == self:
		active = null

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_accept") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		advance_pressed.emit()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ trạng thái sách
func set_closed() -> void:
	is_open = false
	base_l.visible = false
	holder_l.visible = false
	cover.visible = true
	cover.scale = Vector2.ONE
	cover_front.visible = true
	cover_inner.visible = false
	book.position.x = -376.0
	_apply_focus(Focus.COVER)

## Sách mở sẵn (cảnh giữa truyện chạy riêng lẻ).
func set_open() -> void:
	cover.visible = false
	base_l.visible = true
	_reset_left()
	book.position.x = 0.0
	is_open = true
	_apply_focus(Focus.SPREAD)

## Mở bìa: bìa lật qua gáy sang trái, sách trượt vào giữa, camera lùi ra cả hai trang.
func open(duration := 2.2) -> void:
	if is_open:
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(book, "position:x", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_cover_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	focus(Focus.SPREAD, duration)
	await tw.finished
	cover.visible = false
	base_l.visible = true
	_reset_left()
	is_open = true
	play_sfx(land_sound, -4.0)
	_bump()

func _cover_progress(t: float) -> void:
	# t 0→1: scale.x 1 → -1 quanh gáy; nhô lên một chút ở giữa (giả phối cảnh)
	cover.scale = Vector2(cos(t * PI), 1.0 + 0.05 * sin(t * PI))
	cover_front.visible = t < 0.5
	cover_inner.visible = t >= 0.5
	cover.modulate = Color.WHITE.darkened(0.25 * sin(t * PI))
	# nửa sau: mặt trong bìa mang theo trang trái (tranh/chữ) mở ra cùng
	var k := -cos(t * PI)
	holder_l.visible = k > 0.0
	holder_l.z_index = 1                    # nằm trên mặt trong bìa
	holder_l.scale = Vector2(maxf(k, 0.001), 1.0 + 0.05 * sin(t * PI))
	holder_l.position.x = PAGE_POS[Side.LEFT].x * holder_l.scale.x
	holder_l.modulate = cover.modulate

## Gập sách lại (bìa lật về phải).
func close(duration := 1.8) -> void:
	if not is_open:
		return
	base_l.visible = false
	cover.visible = true
	var tw := create_tween().set_parallel()
	tw.tween_property(book, "position:x", -376.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_cover_progress, 1.0, 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	focus(Focus.COVER, duration)
	await tw.finished
	holder_l.visible = false
	is_open = false
	play_sfx(land_sound, -4.0)

func _reset_left() -> void:
	holder_l.visible = true
	holder_l.scale = Vector2.ONE
	holder_l.position.x = PAGE_POS[Side.LEFT].x
	holder_l.modulate = Color.WHITE
	holder_l.z_index = 0

func _bump() -> void:
	var tw := create_tween()
	tw.tween_property(book, "scale", Vector2(1.006, 1.006), 0.06)
	tw.tween_property(book, "scale", Vector2.ONE, 0.18)

# ------------------------------------------------------------------ camera
func focus(where: int, duration := 1.5, zoom_mul := 1.0) -> void:
	if _focus_tween:
		_focus_tween.kill()
	var z: float = FOCUS_ZOOM[where] * zoom_mul
	var p: Vector2 = FOCUS_POINT[where]
	if where == Focus.COVER:
		p = Vector2(book.position.x + 376.0, 0) if is_open else Vector2(0, 0)
	if duration <= 0.0:
		_apply(z, p)
		return
	_from_z = _cam_z
	_from_p = _cam_p
	_to_z = z
	_to_p = p
	# Khi lia xa (trái ↔ phải) máy quay lùi ra một chút giữa đường như người cầm máy thật.
	_arc = clampf(_from_p.distance_to(p) / 600.0, 0.0, 1.0) * CAM_ARC
	_focus_tween = create_tween()
	_focus_tween.tween_method(_cam_step, 0.0, 1.0, duration)
	await _focus_tween.finished

## Đường cong "smootherstep" + lệch pha nhẹ giữa phóng và lia → chuyển động mềm, không đều đều.
func _cam_step(t: float) -> void:
	var e_pos := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
	var tz := clampf(t * 1.08 - 0.04, 0.0, 1.0)
	var e_zoom := tz * tz * (3.0 - 2.0 * tz)
	_cam_p = _from_p.lerp(_to_p, e_pos)
	_cam_z = lerpf(_from_z, _to_z, e_zoom) - _arc * sin(PI * t)

func _apply_focus(where: int) -> void:
	_apply(FOCUS_ZOOM[where], FOCUS_POINT[where])

func _apply(z: float, p: Vector2) -> void:
	_cam_z = z
	_cam_p = p
	_update_stage()

## Máy quay "thở": trôi rất nhẹ (vài px, ~0.2°) để khung hình không bị đứng cứng.
func _process(delta: float) -> void:
	_cam_time += delta
	_update_stage()

func _update_stage() -> void:
	var t := _cam_time
	var drift := Vector2(sin(t * 0.37) * 1.0 + sin(t * 0.91 + 1.3) * 0.45, sin(t * 0.29 + 0.7) * 0.8 + sin(t * 0.77) * 0.35) * CAM_DRIFT
	var rot := (sin(t * 0.23 + 2.1) * 0.7 + sin(t * 0.61) * 0.3) * deg_to_rad(CAM_TILT)
	var z := _cam_z * (1.0 + sin(t * 0.19) * 0.004)
	var xf := Transform2D(rot, Vector2(z, z), 0.0, Vector2.ZERO)
	xf.origin = TWFUI.SCREEN * 0.5 + drift - xf.basis_xform(_cam_p)
	stage.transform = xf

# ------------------------------------------------------------------ trang
func make_art_page(side: int, art: PackedScene, frame: int) -> StoryArtPage:
	var pg := art_page_scene.instantiate() as StoryArtPage
	pg.setup(side, base_texture, PARCHMENT[side], art, frame)
	return pg

func make_text_page(side: int) -> StoryTextPage:
	var pg := text_page_scene.instantiate() as StoryTextPage
	pg.setup(side, base_texture, PARCHMENT[side])
	return pg

func page(side: int) -> Node2D:
	return _pages[side]

func text_page() -> StoryTextPage:
	for s in [Side.RIGHT, Side.LEFT]:
		if _pages[s] is StoryTextPage:
			return _pages[s]
	return null

func art_page() -> StoryArtPage:
	for s in [Side.LEFT, Side.RIGHT]:
		if _pages[s] is StoryArtPage:
			return _pages[s]
	return null

## Đặt ngay hai trang (không lật) – dùng cho trang đầu tiên trước khi mở bìa.
func set_spread(left: Node2D, right: Node2D) -> void:
	for s in [Side.LEFT, Side.RIGHT]:
		if _pages[s]:
			_pages[s].queue_free()
	_put(Side.LEFT, left)
	_put(Side.RIGHT, right)
	_start_pages()

func _put(side: int, pg: Node2D) -> void:
	var h := holder_l if side == Side.LEFT else holder_r
	if pg.get_parent():
		pg.get_parent().remove_child(pg)
	h.add_child(pg)
	pg.position = Vector2.ZERO
	pg.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
	_pages[side] = pg

func _start_pages() -> void:
	for s in [Side.LEFT, Side.RIGHT]:
		if _pages[s] and _pages[s].has_method("on_shown"):
			_pages[s].on_shown()

## Lật sang trang mới: tờ giấy bên phải (trang phải cũ) lật qua gáy, mặt sau là trang trái mới.
func turn_to(left: Node2D, right: Node2D, duration := 1.2) -> void:
	var old_l: Node2D = _pages[Side.LEFT]
	var old_r: Node2D = _pages[Side.RIGHT]
	play_sfx(flip_sound, -11.0)
	# trang phải mới nằm sẵn bên dưới tờ đang lật
	_put(Side.RIGHT, right)
	# tờ lật: nửa đầu là trang phải cũ (co lại về gáy), nửa sau là trang trái mới (mở ra bên trái)
	var sheet := Node2D.new()
	turn_root.add_child(sheet)
	var front := Node2D.new()
	sheet.add_child(front)
	if old_r:
		old_r.get_parent().remove_child(old_r)
		front.add_child(old_r)
		old_r.position = PAGE_POS[Side.RIGHT]
		old_r.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
	var back := Node2D.new()
	sheet.add_child(back)
	if left.get_parent():
		left.get_parent().remove_child(left)
	back.add_child(left)
	left.position = PAGE_POS[Side.LEFT]
	left.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
	back.visible = false
	var shade := Sprite2D.new()   # bóng tờ giấy hắt lên trang bên dưới
	shade.texture = preload("res://assets/cutscenes/storybook/01_Sach/SB_Bong_Trang.png")
	shade.centered = false
	shade.scale = Vector2(1.6, 748.0 / 8.0)
	shade.position = Vector2(0, -394)
	shade.modulate = Color(0, 0, 0, 0)
	turn_root.add_child(shade)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var k := cos(t * PI)               # 1 → -1
		front.visible = k > 0.0
		back.visible = k <= 0.0
		if k > 0.0:
			front.scale = Vector2(k, 1.0 + 0.04 * sin(t * PI))
			front.modulate = Color.WHITE.darkened(0.35 * (1.0 - k))
		else:
			back.scale = Vector2(-k, 1.0 + 0.04 * sin(t * PI))
			back.modulate = Color.WHITE.darkened(0.35 * (1.0 + k))
		shade.scale.x = 1.6 * absf(k) + 0.2
		shade.position.x = 0.0 if k > 0.0 else -shade.scale.x * 256.0
		shade.modulate.a = 0.35 * sin(t * PI)
		, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if old_l:
		old_l.queue_free()
	if old_r:
		old_r.queue_free()
	shade.queue_free()
	_put(Side.LEFT, left)
	sheet.queue_free()
	_start_pages()

# ------------------------------------------------------------------ âm thanh
func play_sfx(stream: AudioStream, volume_db := 0.0) -> AudioStreamPlayer:
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -80.0 if muted else volume_db
	p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p

func play_loop(player: AudioStreamPlayer, stream: AudioStream, volume_db := 0.0, fade := 1.5) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	player.stream = stream
	player.volume_db = -40.0
	if muted:
		return
	player.play()
	create_tween().tween_property(player, "volume_db", volume_db, fade)

func stop_loop(player: AudioStreamPlayer, fade := 1.5) -> void:
	if not player.playing:
		return
	var tw := create_tween()
	tw.tween_property(player, "volume_db", -40.0, fade)
	tw.tween_callback(player.stop)

func set_quill(on: bool) -> void:
	if quill.stream == null:
		return
	if on and not quill.playing and not muted:
		if quill.stream is AudioStreamOggVorbis:
			quill.stream.loop = true
		quill.play()
	elif not on:
		quill.stop()

## Ẩn cả sân khấu rồi xoá.
func hide_and_free(duration := 1.0) -> void:
	stop_loop(music, duration)
	stop_loop(ambience, duration)
	var tw := create_tween()
	tw.tween_property(screen, "modulate:a", 0.0, duration)
	await tw.finished
	queue_free()

## Bỏ qua cutscene: tắt mọi tiếng của sách và ẩn sân khấu ngay, KHÔNG xoá node
## (bước đang chạy dở vẫn còn giữ tham chiếu tới sách, xoá đi sẽ báo lỗi "previously freed").
## Sách bị gỡ cùng scene khi đổi cảnh.
func mute_and_hide() -> void:
	muted = true
	visible = false
	for c in get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).stop()
