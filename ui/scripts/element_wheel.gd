## Vòng chọn đòn đánh thường (thay cho việc mở sổ kỹ năng).
## Bấm Caps Lock: một cục năng lượng bay từ ngọc nguyên tố trên thanh kỹ năng vào giữa màn hình,
## nổ thành lõi năng lượng trên nền tròn, rồi lan theo các đường nối tới 5 ô đòn nền ở 5 đỉnh
## (vòng Ngũ hành). Hệ chưa mở / chưa có đòn nền vẫn hiện nhưng bị khóa.
## Bấm một ô đã mở → đổi đòn đánh thường sang hệ đó và đóng vòng. Bấm Caps Lock lần nữa để đóng.
## Không pause, không giữ focus bàn phím: người chơi vẫn chạy / né bình thường khi vòng đang mở.
extends Control
class_name TWFElementWheel

## Thanh kỹ năng trên HUD: lấy vị trí ngọc nguyên tố làm nơi cục năng lượng bay ra.
@export var skill_bar: TWFSkillBar
@export var toggle_action: StringName = &"element_wheel"
## Hệ mở sẵn, phải giống SkillTreeBinder.starting_elements.
@export var starting_elements: PackedStringArray = ["moc", "hoa"]

## Quả cầu thay cho ngọc trên thanh kỹ năng (bản cảm ứng, thanh kỹ năng đang ẩn).
var orb_override: TWFElementOrb

@export_group("Bố cục (đơn vị khung HUD 1920×1080)")
## Khoảng cách từ tâm tới tâm mỗi ô.
@export var radius := 175.0
@export var slot_size := 96.0
## Bán kính nền tròn phía sau.
@export var panel_radius := 245.0
@export var core_radius := 32.0
@export var label_font_size := 20

@export_group("Nhịp hiệu ứng (giây)")
## Thời gian cục năng lượng bay từ ngọc vào giữa.
@export var fly_time := 0.3
## Lõi bung ra + nền tròn hiện lên sau khi cục năng lượng tới tâm.
@export var bloom_time := 0.22
## Thời gian năng lượng lan từ lõi tới một ô.
@export var spread_time := 0.22
## Độ trễ giữa các đường nối (lan lần lượt theo vòng).
@export var spread_stagger := 0.05
@export var pop_time := 0.18
@export var close_time := 0.14
## Số lượt hạt năng lượng chạy dọc mỗi đường nối trong một giây.
@export var flow_speed := 0.9

## Thứ tự trên vòng theo chiều kim đồng hồ (tương sinh), Mộc ở đỉnh.
const ORDER := ["moc", "hoa", "tho", "kim", "thuy"]
const ELEM_ENUM := {"kim": Constants.Element.KIM, "moc": Constants.Element.MOC, "thuy": Constants.Element.THUY,
	"hoa": Constants.Element.HOA, "tho": Constants.Element.THO}
const ELEM_COLOR := {"moc": Color("6fd08c"), "hoa": Color("ff7a3d"), "tho": Color("d9a85b"),
	"kim": Color("e8e6f0"), "thuy": Color("5aa9ff")}
const LOCK_ICON := preload("res://assets/ui/Man_04_KyNang/01_NutCay/Node_Lock.png")
const GLOW_TEX := preload("res://assets/ui/Man_05_MenuChinh/02_HieuUng/MM_FX_Glow.png")
const PANEL_COLOR := Color(0.04, 0.05, 0.07, 0.8)
const RIM_COLOR := Color(0.86, 0.78, 0.55)
const LOCKED_COLOR := Color(0.42, 0.42, 0.47)
const NEUTRAL_CORE := Color(1.0, 0.88, 0.6)

var is_open := false
var _closing := false
var _t := 0.0                  # giây kể từ lúc mở
var _close_k := 1.0            # 1 → 0 khi đang đóng
var _from := Vector2.ZERO      # nơi cục năng lượng bay ra (ngọc nguyên tố)
var _ctrl := Vector2.ZERO      # điểm điều khiển đường cong bay
var _trail: Array[Vector2] = []
var _core_color := NEUTRAL_CORE
var _back: Control             # nền tròn, vành, ngũ giác, đường nối hệ bị khóa
var _glow: Control             # lớp cộng sáng: đường năng lượng, lõi, cục năng lượng bay
var _slots := {}               # hệ -> Button
var _labels := {}              # hệ -> Label
var _data := {}                # hệ -> SkillData (chỉ hệ dùng được)
var _cur := ""                 # hệ của đòn đánh thường đang dùng
var _caster: SkillCaster
var _wait_release := false     # vòng đã đóng nhưng chuột trái còn giữ: chưa trả đòn đánh thường

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if not InputMap.has_action(toggle_action):
		push_warning("TWFElementWheel: chưa có action '%s' trong Input Map" % toggle_action)
		set_process_unhandled_input(false)
	_back = _make_layer(false)
	_back.draw.connect(_draw_back)
	_glow = _make_layer(true)
	_glow.draw.connect(_draw_glow)
	for el in ORDER:
		_slots[el] = _make_slot(el)

func _exit_tree() -> void:
	if _caster and is_instance_valid(_caster):
		_caster.block_basic = false

## Game tạm dừng (mở bản đồ, sổ, Cài đặt): vòng không chạy tiếp hiệu ứng thu lại được nên phải ẩn ngay,
## không thì nó đứng im đè lên bảng vừa mở.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and visible:
		close()
		_closing = false
		visible = false

# =================== Input ===================

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(toggle_action) and not e.is_echo():
		if is_open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if is_open and (_blocked() or _caster == null or not is_instance_valid(_caster)):
		close()
	# Chỉ trả đòn đánh thường khi đã nhả chuột, tránh cú bấm chọn ô bị tính là một đòn.
	if _wait_release and (_caster == null or not is_instance_valid(_caster)
			or not Input.is_action_pressed(_caster.basic_action)):
		_wait_release = false
		if _caster and is_instance_valid(_caster):
			_caster.block_basic = false
	if not visible:
		return
	if _closing:
		_close_k = maxf(0.0, _close_k - delta / close_time)
		modulate.a = _close_k
		for el in ORDER:
			(_slots[el] as Button).scale = Vector2.ONE * _close_k
		if _close_k <= 0.0:
			_closing = false
			visible = false
	else:
		_t += delta
		_update_slots()
		if _t <= fly_time:
			_trail.push_front(_ball_pos())
			if _trail.size() > 12:
				_trail.pop_back()
	_back.queue_redraw()
	_glow.queue_redraw()

# =================== Mở / đóng ===================

func open() -> void:
	if is_open or _blocked():
		return
	_caster = _find_caster()
	if _caster == null:
		return
	_data = _available()
	is_open = true
	_closing = false
	_close_k = 1.0
	_t = 0.0
	_wait_release = false
	_caster.block_basic = true

	var center := size / 2.0
	_from = _orb_point(center)
	var span := center - _from
	# Bay theo đường cong nhẹ thay vì thẳng tắp.
	_ctrl = (_from + center) / 2.0 + span.orthogonal().normalized() * span.length() * 0.22
	_trail.clear()
	_cur = _elem_of(_caster.basic.skill_id) if _caster.basic else ""
	_core_color = ELEM_COLOR.get(_cur, NEUTRAL_CORE)

	for i in ORDER.size():
		var el: String = ORDER[i]
		var b: Button = _slots[el]
		var lbl: Label = _labels[el]
		var d: SkillData = _data.get(el)
		var current := d != null and el == _cur
		b.disabled = d == null
		b.icon = TWFSkillIcons.get_icon(d) if d else LOCK_ICON
		b.tooltip_text = d.display_name if d else _locked_reason(el)
		_apply_style(b, el, d != null, current)
		lbl.add_theme_color_override("font_color",
			LOCKED_COLOR if d == null else (ELEM_COLOR[el] if current else ELEM_COLOR[el].darkened(0.25)))
		b.position = _slot_center(i) - b.size / 2.0
		b.scale = Vector2.ZERO
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # bấm được khi ô đã hiện xong
		b.visible = true
	modulate.a = 1.0
	visible = true

func close() -> void:
	if not is_open:
		return
	is_open = false
	_closing = true
	_close_k = 1.0
	_wait_release = true
	for el in ORDER:
		(_slots[el] as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE

func _pick(el: String) -> void:
	if not is_open or _caster == null or not is_instance_valid(_caster):
		return
	var d: SkillData = _data.get(el)
	if d == null:
		return
	if _caster.basic == null or _caster.basic.skill_id != d.id:
		var reason := _caster.set_basic(d.id)
		if reason != &"":
			push_warning("Không đổi được đòn đánh thường sang %s: %s" % [d.id, reason])
			return
		_cur = el
		_core_color = ELEM_COLOR[el]
	close()

# =================== Bản cảm ứng ===================

## Chạm màn hình khi vòng đang mở: trúng ô thì chọn. Trả về true nếu cú chạm rơi vào nền tròn;
## chạm ra ngoài thì TWFTouchControls quyết định đóng vòng hay không (đi và né thì không đóng).
func tap(screen_pos: Vector2) -> bool:
	if not is_open:
		return false
	var p := get_global_transform_with_canvas().affine_inverse() * screen_pos
	if p.distance_to(size / 2.0) > panel_radius:
		return false
	for i in ORDER.size():
		# Vùng chạm rộng hơn ô một chút cho vừa ngón tay
		if p.distance_to(_slot_center(i)) <= slot_size * 0.75:
			_pick(ORDER[i])
			return true
	return true

## Đòn nền của hệ kế tiếp trên vòng; null nếu chưa mở thêm hệ nào.
func next_basic(caster: SkillCaster) -> SkillData:
	var available := _available()
	var start := ORDER.find(_elem_of(caster.basic.skill_id)) if caster and caster.basic else -1
	for step in range(1, ORDER.size()):
		var d: SkillData = available.get(ORDER[posmod(start + step, ORDER.size())])
		if d:
			return d
	return null

## Đổi thẳng sang hệ kế tiếp, không mở vòng.
func cycle_next(caster: SkillCaster) -> void:
	var d := next_basic(caster)
	if d == null:
		return
	var reason := caster.set_basic(d.id)
	if reason != &"":
		push_warning("Không đổi được đòn đánh thường sang %s: %s" % [d.id, reason])

# =================== Dòng thời gian ===================

func _line_start(i: int) -> float:
	return fly_time + 0.04 + spread_stagger * i

## Tiến độ năng lượng lan từ lõi tới ô thứ i (0 → 1).
func _line_k(i: int) -> float:
	var u := clampf((_t - _line_start(i)) / spread_time, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)

func _panel_k() -> float:
	var u := clampf((_t - fly_time) / bloom_time, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)

func _update_slots() -> void:
	for i in ORDER.size():
		var b: Button = _slots[ORDER[i]]
		var u := (_t - _line_start(i) - spread_time) / pop_time
		if u <= 0.0:
			b.scale = Vector2.ZERO
			continue
		b.scale = Vector2.ONE * _back_out(minf(u, 1.0))
		if u >= 1.0 and b.mouse_filter != Control.MOUSE_FILTER_STOP:
			b.mouse_filter = Control.MOUSE_FILTER_STOP

func _ball_pos() -> Vector2:
	var u := clampf(_t / fly_time, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var center := size / 2.0
	return _from.lerp(_ctrl, e).lerp(_ctrl.lerp(center, e), e)

static func _back_out(x: float) -> float:
	const C1 := 1.70158
	const C3 := C1 + 1.0
	return 1.0 + C3 * pow(x - 1.0, 3.0) + C1 * pow(x - 1.0, 2.0)

# =================== Vẽ ===================

func _draw_back() -> void:
	var c := size / 2.0
	var pk := _panel_k()
	if pk <= 0.0:
		return
	var r := panel_radius * (0.82 + 0.18 * pk)
	# Nền tròn: mép mềm bằng vài vòng mờ dần ra ngoài.
	for j in 4:
		_back.draw_circle(c, r + 6.0 * (4 - j), Color(PANEL_COLOR, PANEL_COLOR.a * pk * 0.12), true, -1.0, true)
	_back.draw_circle(c, r, Color(PANEL_COLOR, PANEL_COLOR.a * pk), true, -1.0, true)
	_back.draw_arc(c, r, 0.0, TAU, 128, Color(RIM_COLOR, 0.6 * pk), 3.0, true)
	_back.draw_arc(c, r - 12.0, 0.0, TAU, 128, Color(RIM_COLOR, 0.18 * pk), 1.5, true)
	# Ngũ giác nối 5 đỉnh (5 ô).
	var pts := PackedVector2Array()
	for i in ORDER.size():
		pts.append(_slot_center(i))
	pts.append(pts[0])
	_back.draw_polyline(pts, Color(RIM_COLOR, 0.16 * pk), 2.0, true)
	# Đường nối tới hệ bị khóa: nét đứt xám, không có năng lượng chạy.
	for i in ORDER.size():
		if _data.has(ORDER[i]):
			continue
		var k := _line_k(i)
		if k <= 0.0:
			continue
		var seg := _spoke(i)
		_back.draw_dashed_line(seg[0], seg[0].lerp(seg[1], k), Color(LOCKED_COLOR, 0.55 * pk), 2.0, 8.0, true, true)

func _draw_glow() -> void:
	var c := size / 2.0
	# 1. Cục năng lượng bay từ ngọc vào giữa (kèm đuôi).
	if _t < fly_time:
		var n := _trail.size()
		for j in n:
			var f := 1.0 - float(j) / float(n)
			_glow_dot(_trail[j], 6.0 + 16.0 * f, _core_color, 0.45 * f)
		var p := _ball_pos()
		_glow_dot(p, 34.0, _core_color, 0.9)
		_glow.draw_circle(p, 8.0, Color(1, 1, 1, 0.95), true, -1.0, true)
		return
	var t2 := _t - fly_time
	# 2. Đường năng lượng từ lõi tới các ô đã mở.
	for i in ORDER.size():
		var el: String = ORDER[i]
		if not _data.has(el):
			continue
		var k := _line_k(i)
		if k <= 0.0:
			continue
		var seg := _spoke(i)
		var tip: Vector2 = seg[0].lerp(seg[1], k)
		var col: Color = ELEM_COLOR[el]
		_glow.draw_line(seg[0], tip, Color(col, 0.22), 12.0, true)
		_glow.draw_line(seg[0], tip, Color(col, 0.75), 3.0, true)
		if k < 1.0:
			_glow_dot(tip, 20.0, col, 0.9)        # đầu luồng năng lượng đang lan
		else:
			for m in 3:
				var f := fmod(t2 * flow_speed + m / 3.0, 1.0)
				_glow_dot(seg[0].lerp(seg[1], f), 11.0, col, sin(PI * f) * 0.85)
	# 3. Vòng sáng quanh ô đang dùng.
	if _cur != "" and _data.has(_cur):
		var ci := ORDER.find(_cur)
		var b: Button = _slots[_cur]
		if b.scale.x > 0.01:
			var pulse := 0.5 + 0.5 * sin(t2 * 4.0)
			_glow.draw_arc(_slot_center(ci), slot_size * 0.5 * b.scale.x + 6.0, 0.0, TAU, 64,
				Color(_core_color, 0.35 + 0.35 * pulse), 3.0, true)
	# 4. Lõi năng lượng ở tâm.
	var bloom := t2 / bloom_time
	var cr := core_radius * _back_out(clampf(bloom, 0.0, 1.0)) * (1.0 + 0.06 * sin(t2 * 5.0))
	_glow_dot(c, cr * 3.4, _core_color, 0.55)
	_glow.draw_circle(c, cr, Color(_core_color, 0.85), true, -1.0, true)
	_glow.draw_circle(c, cr * 0.5, Color(1, 1, 1, 0.9), true, -1.0, true)
	if bloom < 1.6:                                   # sóng nổ lúc cục năng lượng chạm tâm
		var wave := bloom / 1.6
		_glow.draw_arc(c, core_radius * (1.0 + wave * 4.0), 0.0, TAU, 64,
			Color(_core_color, 0.8 * (1.0 - wave)), 4.0, true)
	for m in 6:                                        # tia lửa quay quanh lõi
		var ang := t2 * 1.6 + m * TAU / 6.0
		var rr := cr * 1.6 + 4.0 * sin(t2 * 3.0 + m)
		_glow.draw_circle(c + Vector2(cos(ang), sin(ang)) * rr, 3.0, _core_color.lightened(0.4), true, -1.0, true)

func _glow_dot(p: Vector2, r: float, col: Color, a: float) -> void:
	_glow.draw_texture_rect(GLOW_TEX, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, a))

## Đoạn nối từ mép lõi tới mép ô thứ i.
func _spoke(i: int) -> Array[Vector2]:
	var c := size / 2.0
	var dir := _dir(i)
	return [c + dir * core_radius * 0.9, c + dir * (radius - slot_size * 0.5)]

func _dir(i: int) -> Vector2:
	var ang := -PI / 2.0 + TAU * i / ORDER.size()
	return Vector2(cos(ang), sin(ang))

func _slot_center(i: int) -> Vector2:
	return size / 2.0 + _dir(i) * radius

# =================== Dữ liệu ===================

## Hệ đã mở và có đòn nền → SkillData đòn nền.
func _available() -> Dictionary:
	var out := {}
	for el in ORDER:
		if not _element_unlocked(el):
			continue
		var basic := _basic_of(el)
		if basic:
			out[el] = basic
	return out

func _basic_of(el: String) -> SkillData:
	for s in SkillDB.get_by_element(ELEM_ENUM[el]):
		if s.is_basic():
			return s
	return null

func _locked_reason(el: String) -> String:
	var n: String = TWFSkillTree.ELEM_NAME.get(el, el)
	if not _element_unlocked(el):
		return "Hệ %s chưa mở khóa" % n
	return "Hệ %s chưa có đòn đánh thường" % n

## Cùng luật với SkillTreeBinder._element_unlocked.
func _element_unlocked(el: String) -> bool:
	return el in starting_elements or WorldState.is_set("skilltree.element." + el)

func _elem_of(id: StringName) -> String:
	var d := SkillDB.get_skill(id)
	if d:
		for el in ELEM_ENUM:
			if ELEM_ENUM[el] == d.element:
				return el
	return ""

func _find_caster() -> SkillCaster:
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	return p.skill_caster if p else null

func _blocked() -> bool:
	return DialogManager.is_running() or CutsceneDirector.is_playing()

## Tâm ngọc nguyên tố, đổi sang tọa độ của vòng (HUD có scale nên phải đổi qua canvas).
func _orb_point(fallback: Vector2) -> Vector2:
	var orb: TWFElementOrb = orb_override if orb_override else (skill_bar.orb if skill_bar else null)
	if orb and orb.is_visible_in_tree():
		return get_global_transform_with_canvas().affine_inverse() \
			* (orb.get_global_transform_with_canvas() * (orb.size / 2.0))
	return Vector2(fallback.x, size.y)

# =================== Giao diện ===================

func _make_layer(additive: bool) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		c.material = mat
	add_child(c)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _make_slot(el: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE        # không cướp WASD / Space
	b.custom_minimum_size = Vector2(slot_size, slot_size)
	b.size = b.custom_minimum_size
	b.pivot_offset = b.size / 2.0
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.visible = false
	b.pressed.connect(_pick.bind(el))
	var lbl := Label.new()
	lbl.text = TWFSkillTree.ELEM_NAME.get(el, el)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", label_font_size)
	lbl.size = Vector2(slot_size + 40.0, label_font_size + 8.0)
	lbl.position = Vector2(-20.0, slot_size + 4.0)
	b.add_child(lbl)
	add_child(b)
	_labels[el] = lbl
	return b

func _apply_style(b: Button, el: String, unlocked: bool, current: bool) -> void:
	var c: Color = ELEM_COLOR[el] if unlocked else LOCKED_COLOR
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.06, 0.08, 0.95) if unlocked else Color(0.03, 0.03, 0.04, 0.95)
	s.border_color = c if current else c.darkened(0.35)
	s.set_border_width_all(5 if current else 3)
	s.set_corner_radius_all(int(slot_size / 2.0))
	# Ổ khóa nhỏ hơn icon skill.
	s.set_content_margin_all(slot_size * (0.3 if not unlocked else 0.16))
	var hover := s.duplicate() as StyleBoxFlat
	hover.bg_color = c.darkened(0.72)
	hover.border_color = c
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, s)
	for st in ["hover", "pressed"]:
		b.add_theme_stylebox_override(st, hover)
