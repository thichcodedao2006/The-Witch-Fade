class_name TWFTouchSkillButton
extends TWFTouchButton
## Nút chiêu tròn: icon, quạt hồi chiêu, số giây, báo thiếu mana, vòng kéo để ngắm.
## Mọi trạng thái đọc thẳng từ SkillCaster, giống TWFSkillSlot của bản máy tính.

## Quạt hồi chiêu nhích từng nấc chừng này phần của vòng tròn, đỡ phải vẽ lại nút ở mọi khung hình.
const SWEEP_STEPS := 60
const SWEEP_COLOR := Color(EDGE_COLOR, 0.8)
const NO_MANA_TINT := Color(0.55, 0.6, 0.75)
const AIM_RIM := Color("#EBC27A")

## Icon chiếm chừng này đường kính nút.
@export_range(0.1, 1.2) var icon_cover := 0.72
@export_group("Vòng kéo")
@export var drag_radius := 160.0
@export var drag_knob_radius := 44.0
@export var drag_ring_color := Color(0.604, 0.482, 0.345, 0.9)
@export_group("Vòng combo")
@export var combo_color := Color(0.62, 0.82, 0.29)
@export var combo_width := 6.0

@onready var _time: Label = $Time

var caster: SkillCaster
var data: SkillData
## Độ lệch của ngón khi đang ngắm; Vector2.INF = không vẽ vòng kéo.
var aim_offset := Vector2.INF:
	set(v):
		if v != aim_offset:
			aim_offset = v
			z_index = 1 if v != Vector2.INF else 0      # vòng kéo nằm trên các nút bên cạnh
			queue_redraw()

var _icon: Texture2D
var _cooldown := 0.0
var _combo := 0.0
var _affordable := true

func bind(p_caster: SkillCaster, p_data: SkillData) -> void:
	caster = p_caster
	data = p_data
	_icon = TWFSkillIcons.get_icon(p_data) if p_data else null
	_cooldown = 0.0
	_combo = 0.0
	_affordable = true
	_time.visible = false
	queue_redraw()

func _process(_delta: float) -> void:
	if caster == null or data == null or not is_instance_valid(caster) or not is_visible_in_tree():
		return
	var cooldown := ceilf(caster.get_cooldown_ratio(data) * SWEEP_STEPS) / SWEEP_STEPS
	var combo := ceilf(caster.get_combo_ratio(data) * SWEEP_STEPS) / SWEEP_STEPS
	var affordable := caster.can_afford(data)
	if not is_equal_approx(cooldown, _cooldown) or not is_equal_approx(combo, _combo) or affordable != _affordable:
		_cooldown = cooldown
		_combo = combo
		_affordable = affordable
		queue_redraw()
	var left := caster.get_cooldown_left(data)
	_time.visible = left > 0.0
	if left > 0.0:
		_time.text = ("%.1f" % left) if left < 10.0 else str(ceili(left))

func _draw_content(center: Vector2, r: float) -> void:
	if _icon:
		_draw_disc_texture(_icon, center, r * minf(1.0, icon_cover * sqrt(2.0)),
			Vector2.ONE * icon_cover / minf(1.0, icon_cover * sqrt(2.0)), Color.WHITE if _affordable else NO_MANA_TINT)
	if _cooldown > 0.0:
		var pts := PackedVector2Array([center])
		for i in SEGMENTS + 1:
			pts.append(center + Vector2.from_angle(-PI * 0.5 - TAU * _cooldown * i / SEGMENTS) * r)
		draw_colored_polygon(pts, SWEEP_COLOR)

func _draw() -> void:
	super()
	var c := size * 0.5
	if _combo > 0.0:
		draw_arc(c, radius() - combo_width, -PI * 0.5, -PI * 0.5 + TAU * _combo, SEGMENTS, combo_color, combo_width, true)
	if aim_offset == Vector2.INF:
		return
	draw_arc(c, radius() + 2.0, 0.0, TAU, SEGMENTS, AIM_RIM, 5.0, true)
	draw_arc(c, drag_radius, 0.0, TAU, 64, drag_ring_color, 4.0, true)
	var knob := c + aim_offset.limit_length(drag_radius)
	draw_circle(knob, drag_knob_radius, Color(EDGE_COLOR, 0.75), true, -1.0, true)
	draw_arc(knob, drag_knob_radius, 0.0, TAU, SEGMENTS, AIM_RIM, 4.0, true)
