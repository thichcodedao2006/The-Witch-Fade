class_name StoryTextPage
extends Node2D

## Trang chữ: giấy + hoa văn vương miện + các đoạn văn hiện dần như mực đang viết.
## Bố cục giống bản video (toạ độ trang 1336×1496): lề trái 196, rộng 944, dòng 80 px, cỡ chữ 58.

const X := 196.0
const MAX_W := 944.0
const FIRST_BASELINE := 330.0
const LINE_H := 80.0
const PARA_GAP := 36.0
const FONT_SIZE := 56
const CAP_SIZE := 146              ## chữ hoa đầu đoạn (Cormorant SC, cao bằng chữ Texturina 130 cũ)
const INK := Color("1d3338")
const RED := Color("9e3b36")
const GOLD := Color("c39a48")
const CREAM := Color("f6e7c4")

@export var font: Font
@export var cap_font: Font
@export var fleuron_texture: Texture2D

@onready var parchment: Sprite2D = $Parchment
@onready var flourish: Sprite2D = $Flourish
@onready var body: Node2D = $Body

var _y := FIRST_BASELINE
var _setup: Array = []

func setup(side: int, base: Texture2D, region: Rect2) -> void:
	_setup = [side, base, region]
	if is_node_ready():
		_apply()

func _ready() -> void:
	flourish.modulate.a = 0.0
	if not _setup.is_empty():
		_apply()

func _apply() -> void:
	parchment.texture = _setup[1]
	parchment.region_enabled = true
	parchment.region_rect = _setup[2]
	parchment.scale = Vector2(2, 2)

func on_shown() -> void:
	pass

## Hoa văn ❦ đỏ ở đầu trang (mở đầu một đoạn truyện mới).
func add_fleuron() -> void:
	if fleuron_texture == null:
		return
	var f := Sprite2D.new()
	f.texture = fleuron_texture
	f.position = Vector2(668, _y - 2)
	f.modulate.a = 0.0
	body.add_child(f)
	create_tween().tween_property(f, "modulate:a", 1.0, 0.7).set_delay(0.3)
	_y += 84.0

func show_flourish(duration := 1.2) -> void:
	if flourish.modulate.a < 1.0:
		create_tween().tween_property(flourish, "modulate:a", 1.0, duration)

## Thêm một đoạn (chưa hiện chữ). drop_cap: chữ cái đầu to trong ô đỏ, 2 dòng đầu thụt vào.
func add_paragraph(text: String, drop_cap := false) -> StoryParagraph:
	var p := StoryParagraph.new()
	body.add_child(p)
	var lines: Array[String] = []
	var xs: Array[float] = []
	var lh := LINE_H
	if drop_cap and text.length() > 1:
		lh = 78.0
		var cap := _make_cap(text.left(1), Vector2(X, _y))
		p.add_child(cap)
		p.cap = cap
		lines = _wrap(text.substr(1).strip_edges(), [MAX_W - 175.0, MAX_W - 175.0, MAX_W])
		for j in lines.size():
			xs.append(X + 175.0 if j < 2 else X)
	else:
		lines = _wrap(text, [MAX_W])
		for j in lines.size():
			xs.append(X)
	var asc := font.get_ascent(FONT_SIZE)
	for j in lines.size():
		var l := Label.new()
		l.text = lines[j]
		l.add_theme_font_override(&"font", font)
		l.add_theme_font_size_override(&"font_size", FONT_SIZE)
		l.add_theme_color_override(&"font_color", INK)
		l.position = Vector2(xs[j], _y + j * lh - asc)
		l.visible_characters = 0
		p.add_child(l)
		p.lines.append(l)
	if drop_cap:
		_y += maxf(lines.size(), 2) * lh + 40.0
	else:
		_y += lines.size() * lh + PARA_GAP
	return p

## Ngắt dòng theo độ rộng thật của font. widths[i] = độ rộng dòng i (dòng sau dùng phần tử cuối).
func _wrap(text: String, widths: Array) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for w in text.split(" ", false):
		var t := w if cur == "" else cur + " " + w
		var maxw: float = widths[mini(out.size(), widths.size() - 1)]
		if cur != "" and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > maxw:
			out.append(cur)
			cur = w
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out

func _make_cap(ch: String, at: Vector2) -> Control:
	var box := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED
	box.add_theme_stylebox_override(&"panel", sb)
	box.position = at + Vector2(0, -52)
	box.size = Vector2(150, 150)
	var inner := Panel.new()
	var sb2 := StyleBoxFlat.new()
	sb2.draw_center = false
	sb2.border_color = GOLD
	sb2.set_border_width_all(5)
	inner.add_theme_stylebox_override(&"panel", sb2)
	inner.position = Vector2(8, 8)
	inner.size = Vector2(134, 134)
	box.add_child(inner)
	var l := Label.new()
	l.text = ch
	l.add_theme_font_override(&"font", cap_font if cap_font else font)
	l.add_theme_font_size_override(&"font_size", CAP_SIZE)
	l.add_theme_color_override(&"font_color", CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(150, 150)
	# đường chân chữ cách mép trên ô 122 px (như bản video)
	var cf: Font = cap_font if cap_font else font
	l.position = Vector2(0, 122.0 - cf.get_ascent(CAP_SIZE))
	box.add_child(l)
	box.modulate.a = 0.0
	return box
