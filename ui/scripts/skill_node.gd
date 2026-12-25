## Một nút trên cây kỹ năng. Cấu hình trong scene (Inspector):
##   kind, skill_id, power_tier, required_points, requires (node_id các nút cha).
## Giữ chuột trái lên nút "có thể mở" ~1 giây để mở khoá (hiệu ứng TWFUnlockVFX).
## Nút skill đã học (kể cả nút nâng cấp Lv2) có thể kéo thả vào thanh kỹ năng.
## Nút gốc (ROOT = đòn nền) đã có: nhấp chuột trái để chọn làm đòn đánh thường.
##
## Phân biệt trạng thái cho người chơi:
##   OWNED     – icon đủ màu, khung xanh. Đòn nền đang dùng có thêm nhãn "LMB".
##   AVAILABLE – icon xám (chưa sở hữu), khung vàng có vầng sáng nhịp thở + nhãn "+1".
##   LOCKED    – icon tối, ổ khoá.
extends Control
class_name TWFSkillNode
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal unlock_requested(node: TWFSkillNode)
signal basic_requested(node: TWFSkillNode)
signal hovered(node: TWFSkillNode, on: bool)

enum Kind { ROOT, UNLOCK, UPGRADE, POWER, ULT }
enum State { OWNED, AVAILABLE, LOCKED }

@export var kind: Kind = Kind.UNLOCK
@export var skill_id: StringName = &""
@export_range(0, 3) var power_tier := 0
## Số điểm đã đầu tư vào hệ này cần có (bậc 2: 1, bậc 3: 3, bậc 4: 5).
@export var required_points := 0
## node_id (tên node) các nút phải mở trước.
@export var requires: Array[StringName] = []
@export var caption := "":
	set(v):
		caption = v
		if is_node_ready(): $Caption/Label.text = v
@export var hold_time := 1.0

@onready var icon: TextureRect = $Clip/Icon
@onready var frame: TextureRect = $Frame
@onready var lock: Control = $Lock
@onready var hover_fx: Control = $Hover
@onready var vfx: TWFUnlockVFX = $VFX

## Khung bát giác (nút Sức mạnh) thay cho khung vuông.
@export var octagon := false

const DIR := "res://assets/ui/Man_04_KyNang/01_NutCay/"
var _tex := {}

var state: State = State.LOCKED
var _holding := false
var _hold_t := 0.0
var _active_basic := false

const COLOR_AVAILABLE := Color(1.0, 0.82, 0.35)
const COLOR_ACTIVE := Color(0.62, 0.86, 0.42)
static var _gray_shader: Shader
var _icon_mat: ShaderMaterial
var _glow: TextureRect
var _glow_tw: Tween
var _badge: Label

func _ready() -> void:
	var shape := "Power" if octagon else "Skill"
	_tex = {
		State.OWNED: load(DIR + "Node_%s_Owned.png" % shape),
		State.AVAILABLE: load(DIR + "Node_%s_Available.png" % shape),
		State.LOCKED: load(DIR + "Node_%s_Locked.png" % shape),
	}
	$Well.texture = load(DIR + "Node_Well_%s.png" % shape)
	$Clip.texture = load(DIR + "Node_Mask_%s.png" % shape)
	$Caption/Label.text = caption
	_build_state_fx()
	hover_fx.visible = false
	mouse_entered.connect(func(): hover_fx.visible = true; hovered.emit(self, true))
	mouse_exited.connect(func(): hover_fx.visible = false; _stop_hold(); hovered.emit(self, false))
	set_state(state)

func node_id() -> StringName:
	return StringName(name)

func set_icon(tex: Texture2D) -> void:
	icon.texture = tex

func set_state(s: State) -> void:
	state = s
	if not is_node_ready():
		return
	if not _tex.is_empty():
		frame.texture = _tex[s]
	lock.visible = s == State.LOCKED
	icon.modulate = Color(0.35, 0.33, 0.3, 0.5) if s == State.LOCKED else Color.WHITE
	$Caption/Label.modulate = Color(1, 1, 1, 0.55) if s == State.LOCKED else Color.WHITE
	# Chưa sở hữu → icon trắng đen; chỉ skill đã học mới có màu.
	if _icon_mat:
		_icon_mat.set_shader_parameter("saturation", 1.0 if s == State.OWNED else 0.0)
		_icon_mat.set_shader_parameter("brightness", 0.8 if s == State.AVAILABLE else 1.0)
	_set_glow(s == State.AVAILABLE)
	_update_badge()

## Binder gọi: nút gốc này có đang là đòn đánh thường không.
func set_active_basic(on: bool) -> void:
	_active_basic = on
	if is_node_ready():
		_update_badge()

# ---------- Hiệu ứng trạng thái (tạo bằng code, không cần sửa skill_node.tscn) ----------

func _build_state_fx() -> void:
	if _gray_shader == null:
		_gray_shader = Shader.new()
		_gray_shader.code = """shader_type canvas_item;
uniform float saturation = 1.0;
uniform float brightness = 1.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(g), c.rgb, saturation) * brightness;
	COLOR = c;
}"""
	_icon_mat = ShaderMaterial.new()
	_icon_mat.shader = _gray_shader
	icon.material = _icon_mat

	# Vầng sáng vàng phía sau khung, nhịp thở khi "có thể mở".
	_glow = TextureRect.new()
	_glow.name = "AvailableGlow"
	_glow.texture = (hover_fx as TextureRect).texture
	_glow.position = hover_fx.position
	_glow.size = hover_fx.size
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.modulate = Color(COLOR_AVAILABLE, 0.0)
	_glow.visible = false
	add_child(_glow)
	move_child(_glow, frame.get_index())

	# Nhãn nhỏ góc trên phải: "+1" (có thể mở) / "LMB" (đòn nền đang dùng).
	_badge = Label.new()
	_badge.name = "StateBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.position = Vector2(50, -14)
	_badge.size = Vector2(40, 24)
	_badge.add_theme_font_size_override("font_size", 15)
	_badge.add_theme_font_override("font", _FONT_BOLD)
	_badge.add_theme_constant_override("outline_size", 6)
	_badge.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	_badge.visible = false
	add_child(_badge)
	move_child(_badge, vfx.get_index())

func _set_glow(on: bool) -> void:
	if _glow == null:
		return
	if _glow_tw:
		_glow_tw.kill()
		_glow_tw = null
	_glow.visible = on
	if not on:
		return
	_glow.modulate.a = 0.15
	_glow_tw = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_glow_tw.tween_property(_glow, "modulate:a", 0.75, 0.8)
	_glow_tw.tween_property(_glow, "modulate:a", 0.15, 0.8)

func _update_badge() -> void:
	if _badge == null:
		return
	if state == State.AVAILABLE:
		_badge.text = "+1"
		_badge.add_theme_color_override("font_color", COLOR_AVAILABLE)
		_badge.visible = true
	elif state == State.OWNED and _active_basic:
		_badge.text = "LMB"
		_badge.add_theme_color_override("font_color", COLOR_ACTIVE)
		_badge.visible = true
	else:
		_badge.visible = false

## Gọi khi mở khoá thành công: phát phần bùng nổ.
func play_unlock() -> void:
	vfx.play_burst()

## Gọi khi không mở được (thiếu điểm…): huỷ hiệu ứng giữ.
func reject() -> void:
	vfx.cancel()
	var tw := create_tween()
	for dx in [6.0, -6.0, 3.0, 0.0]:
		tw.tween_property(frame, "position:x", frame.position.x + dx, 0.04)

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and state == State.OWNED and kind == Kind.ROOT:
		basic_requested.emit(self)          # đổi đòn đánh thường
		accept_event()
		return
	if mb.pressed and state == State.AVAILABLE:
		_holding = true
		_hold_t = 0.0
		accept_event()
	elif not mb.pressed:
		_stop_hold()

func _stop_hold() -> void:
	if _holding:
		_holding = false
		vfx.cancel()

func _process(delta: float) -> void:
	if not _holding:
		return
	_hold_t += delta
	vfx.set_hold(_hold_t / hold_time)
	if _hold_t >= hold_time:
		_holding = false
		unlock_requested.emit(self)

## Kéo thả: nút mở khoá, nút nâng cấp Lv2 và tuyệt kỹ đã học.
func _get_drag_data(_at: Vector2) -> Variant:
	if _holding or state != State.OWNED or skill_id == &"" or not (kind == Kind.UNLOCK or kind == Kind.UPGRADE or kind == Kind.ULT):
		return null           # đòn nền (ROOT) cố định, nút Sức mạnh không có skill: không kéo
	var p := TextureRect.new()
	p.texture = icon.texture
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.size = Vector2(72, 72) * get_global_transform().get_scale()
	p.modulate.a = 0.85
	set_drag_preview(p)
	return {"skill_id": skill_id, "ult": kind == Kind.ULT}
