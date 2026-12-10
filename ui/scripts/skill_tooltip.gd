## Bảng thông tin khi rê chuột lên một nút kỹ năng.
## info = { name, code, header_color(Color), icon, type_line, level_line, status_line, status_good(bool),
##          rows: [[tên, giá trị]…], lv2: String, desc: String, footer: String }
##
## - Rời nút thì chờ hide_grace giây mới ẩn → kịp rê chuột sang bảng; đang ở trên bảng thì giữ nguyên.
## - Mô tả dài: cuộn bằng con lăn chuột trên phần mô tả.
## - Mô tả tự tô màu + in đậm số liệu, trạng thái (Độc, Choáng…), "sát thương", "Lv2:".
##   Vẫn nhận BBCode viết tay trong SkillData.description ([b], [color=…]…).
extends Control
class_name TWFSkillTooltip

## Thời gian chờ trước khi ẩn khi chuột rời nút — đủ để rê sang bảng.
@export var hide_grace := 0.25

const NUM_COLOR := "#8E1F22"      # số liệu, sát thương
const LV_COLOR := "#24491B"       # "Lv2:"
## Từ khoá → màu. Chỉ khớp nguyên từ (không khớp giữa chữ khác).
const KEYWORDS := {
	"Thiêu đốt": "#B5401A", "Cháy": "#B5401A",
	"Độc": "#3E7D1F",
	"Choáng": "#8A6200",
	"Trói": "#6B4A1E", "Gai": "#6B4A1E",
	"Chậm": "#2F5F8A",
	"Ngủ": "#5A3F8A",
	"Vững": "#2F6B5A",
	"Power": NUM_COLOR, "sát thương": NUM_COLOR,
}
const _LETTERS := "A-Za-zÀ-ÖØ-öø-ỹ"     # chữ cái Latin + tiếng Việt (bỏ dấu ×, ÷)

static var _hl_re: RegEx
static var _tag_re: RegEx

@onready var header: ColorRect = $Header
@onready var name_label: Label = $Header/Name
@onready var code_label: Label = $Header/Code
@onready var icon: TextureRect = $IconClip/Icon
@onready var type_line: Label = $TypeLine
@onready var level_line: Label = $LevelLine
@onready var status_line: Label = $StatusLine
@onready var rows: GridContainer = $Body/Rows
@onready var lv2: Label = $Body/Lv2
@onready var desc: RichTextLabel = $Body/Desc
@onready var footer: Label = $Footer

var _hide_timer := -1.0
var _was_hovered := false

func _ready() -> void:
	# Font mô tả: nghiêng như cũ; chữ đậm = nghiêng đậm cùng họ font.
	var it := get_theme_font("font", &"InkItalic")
	desc.add_theme_font_override("normal_font", it)
	if it is FontVariation:
		var bi := FontVariation.new()
		bi.base_font = (it as FontVariation).base_font
		var v: Dictionary = (it as FontVariation).variation_opentype.duplicate()
		v[2003265652] = 800            # 'wght'
		bi.variation_opentype = v
		desc.add_theme_font_override("bold_font", bi)
	set_process(false)

func show_info(info: Dictionary, at: Vector2) -> void:
	_hide_timer = -1.0
	_was_hovered = false
	header.color = info.get("header_color", Color("#1d3a30"))
	name_label.text = info.get("name", "")
	code_label.text = ""                     # không hiện mã skill (MOC-00…) cho người chơi
	code_label.visible = false
	icon.texture = info.get("icon")
	type_line.text = info.get("type_line", "")
	level_line.text = info.get("level_line", "")
	status_line.text = info.get("status_line", "")
	status_line.add_theme_color_override("font_color", Color("#24491b") if info.get("status_good", true) else Color("#6e450a"))
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	for r in info.get("rows", []):
		var k := Label.new()
		k.theme_type_variation = &"InkLabelFaded"
		k.text = str(r[0])
		rows.add_child(k)
		var v := Label.new()
		v.theme_type_variation = &"InkBodyBold"
		v.text = str(r[1])
		rows.add_child(v)
	lv2.text = info.get("lv2", "")
	lv2.visible = lv2.text != ""
	var d := str(info.get("desc", "")).strip_edges()
	desc.text = highlight(d)
	desc.visible = d != ""
	desc.scroll_to_line(0)
	footer.text = info.get("footer", "")
	visible = true
	set_process(true)
	await get_tree().process_frame
	var p := at
	var limit: Vector2 = (get_parent() as Control).size
	p.x = clampf(p.x, 16, limit.x - size.x - 16)
	p.y = clampf(p.y, 16, limit.y - size.y - 16)
	position = p

## Chuột rời nút / ô: ẩn sau hide_grace giây, trừ khi chuột kịp vào bảng.
func request_hide() -> void:
	if visible and _hide_timer < 0.0 and not _was_hovered:
		_hide_timer = hide_grace

func hide_now() -> void:
	visible = false
	_hide_timer = -1.0
	_was_hovered = false
	set_process(false)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		hide_now()
		return
	# Đang kéo kỹ năng vào thanh: ẩn để bảng không chắn chỗ thả.
	if get_viewport().gui_is_dragging():
		hide_now()
		return
	if get_global_rect().has_point(get_global_mouse_position()):
		_was_hovered = true
		_hide_timer = -1.0
	elif _was_hovered:
		hide_now()                         # đã vào bảng rồi rời ra
	elif _hide_timer >= 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			hide_now()

# =================== Tô màu mô tả ===================

## Thêm BBCode tô màu / in đậm cho mô tả. Bỏ qua phần nằm trong thẻ BBCode có sẵn.
static func highlight(text: String) -> String:
	if _tag_re == null:
		_tag_re = RegEx.create_from_string("\\[[^\\]]*\\]")
	var out := ""
	var last := 0
	for m in _tag_re.search_all(text):
		out += _highlight_plain(text.substr(last, m.get_start() - last)) + m.get_string()
		last = m.get_end()
	return out + _highlight_plain(text.substr(last))

static func _regex() -> RegEx:
	if _hl_re == null:
		var kws: Array = KEYWORDS.keys()
		kws.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		var L := _LETTERS
		var num := "\\d+(?:[.,]\\d+)?"
		var unit := "(?:\\s?(?:%|°|giây|tầng|stack|m(?![" + L + "])|s(?![" + L + "])))?"
		var pattern := "(Lv\\d+:)" \
			+ "|(?<![" + L + "])(" + "|".join(kws) + ")(?![" + L + "])" \
			+ "|(?<![" + L + "\\d.,])((?:[+×]\\s?)?" + num + "(?:\\s?[/–-]\\s?" + num + ")*" + unit + ")"
		_hl_re = RegEx.create_from_string(pattern)
	return _hl_re

static func _highlight_plain(s: String) -> String:
	var out := ""
	var last := 0
	for m in _regex().search_all(s):
		out += s.substr(last, m.get_start() - last)
		var t := m.get_string()
		var color := NUM_COLOR
		if m.get_string(1) != "":
			color = LV_COLOR
			if m.get_start() > 0:
				out = out.rstrip(" ") + "\n"   # "Lv2:" xuống dòng riêng cho dễ đọc
		elif m.get_string(2) != "":
			color = KEYWORDS[t]
		out += "[b][color=%s]%s[/color][/b]" % [color, t]
		last = m.get_end()
	return out + s.substr(last)
