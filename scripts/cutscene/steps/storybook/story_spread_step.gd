class_name StorySpreadStep
extends CutsceneStep

## Sổ chuyện: sang một cặp trang mới – một trang tranh (art) và một trang chữ (trống, chữ do StoryTextStep viết).
## turn = false: đặt ngay (dùng cho trang đầu, trước khi mở bìa). turn = true: lật trang.

## Tranh minh hoạ (scene gốc StoryArt, khung 1000×920).
@export var art: PackedScene
@export var art_side := StoryBook.Side.LEFT
@export var frame := StoryBook.Frame.ROYAL
## Hoa văn ❦ đỏ ở đầu trang chữ.
@export var fleuron := false
@export var turn := true
@export var duration := 1.2

func run() -> void:
	var book := StoryBook.active
	if book == null:
		push_warning("%s: chưa có StoryBook" % name)
		return
	var text_side := StoryBook.Side.RIGHT if art_side == StoryBook.Side.LEFT else StoryBook.Side.LEFT
	var art_pg := book.make_art_page(art_side, art, frame)
	var txt_pg := book.make_text_page(text_side)
	if fleuron:
		txt_pg.ready.connect(txt_pg.add_fleuron, CONNECT_ONE_SHOT)
	var l: Node2D = art_pg if art_side == StoryBook.Side.LEFT else txt_pg
	var r: Node2D = txt_pg if art_side == StoryBook.Side.LEFT else art_pg
	if turn and book.is_open:
		await book.turn_to(l, r, duration)
	else:
		book.set_spread(l, r)
