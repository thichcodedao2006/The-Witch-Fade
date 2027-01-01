class_name TWFFishDiscoveryCard
extends Control

## Thẻ "Loài mới" hiển thị bên phải màn hình khi câu được một loài cá lần đầu tiên.
## Nhận dữ liệu thuần từ HudBinder qua EventBus, không tham chiếu gameplay.

@export_group("Màu theo độ hiếm")
@export var card_bg_color := Color("#1B1512")
@export var common_border := Color("#C5A872")
@export var common_band := Color("#2B231B")
@export var common_rarity_text := Color("#DEC99E")
@export var rare_border := Color("#6BAED6")
@export var rare_band := Color("#1A2836")
@export var rare_rarity_text := Color("#A8D7F5")
@export var legendary_border := Color("#58C88A")
@export var legendary_band := Color("#162E24")
@export var legendary_rarity_text := Color("#8CE6B4")
@export var star_color := Color("#F5D36C")

@export_group("Animation")
@export var slide_offset_x: float = 540.0
@export var enter_tilt_deg: float = 8.5
@export var idle_bob_px: float = 4.0
@export var idle_bob_speed: float = 2.4
@export var fish_swim_deg: float = 4.5
@export var fish_swim_speed: float = 3.2

@onready var back_glow: TWFFishDiscoveryFX = $BackGlow
@onready var card: PanelContainer = $Card
@onready var lower_band: ColorRect = $Card/Clip/LowerBand
@onready var header_row: Control = $Card/Clip/Content/VBox/HeaderRow
@onready var header_line_l: ColorRect = $Card/Clip/Content/VBox/HeaderRow/LineL
@onready var header_line_r: ColorRect = $Card/Clip/Content/VBox/HeaderRow/LineR
@onready var name_label: Label = $Card/Clip/Content/VBox/NameLabel
@onready var fish_icon: TextureRect = $Card/Clip/Content/VBox/ArtArea/FishIcon
@onready var rarity_label: Label = $Card/Clip/Content/VBox/RarityBox/RarityLabel
@onready var flash_overlay: ColorRect = $Card/Clip/FlashOverlay
@onready var shine_overlay: TWFFishDiscoveryFX = $Card/Clip/ShineOverlay
@onready var sparkles: TWFFishDiscoveryFX = $Sparkles
@onready var footer_prompt: Control = $FooterPrompt
@onready var _stars: Array[Label] = [
	$Card/Clip/Content/VBox/RarityBox/StarsRow/Star1,
	$Card/Clip/Content/VBox/RarityBox/StarsRow/Star2,
	$Card/Clip/Content/VBox/RarityBox/StarsRow/Star3,
]

var _card_style: StyleBoxFlat
var _card_rest := Vector2.ZERO
var _glow_rest := Vector2.ZERO
var _fish_rest := Vector2.ZERO
var _t: float = 0.0
var _idle_bob: bool = false
var _fish_idle: bool = false
var _dismissing: bool = false
var _anim_tween: Tween
var _exit_tween: Tween


func _ready() -> void:
	visible = false
	set_process(false)
	_card_rest = card.position
	_glow_rest = back_glow.position
	_fish_rest = fish_icon.position
	card.pivot_offset = card.size * 0.5
	fish_icon.pivot_offset = fish_icon.size * 0.5

	# Nhân bản StyleBoxFlat để đổi màu viền runtime không làm bẩn tài nguyên gốc.
	var base_style := card.get_theme_stylebox("panel")
	if base_style is StyleBoxFlat:
		_card_style = base_style.duplicate() as StyleBoxFlat
		card.add_theme_stylebox_override("panel", _card_style)
	for s in _stars:
		s.draw.connect(_draw_star.bind(s))
	_refresh_key_label()
	TWFSettings.add_keybind_listener(_refresh_key_label)


## Vẽ ngôi sao bằng hình: phông chữ của game không có ký hiệu sao, bản web sẽ ra ô vuông.
func _draw_star(s: Label) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(s.size * 0.5 + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * (21.0 if i % 2 == 0 else 9.0))
	s.draw_colored_polygon(points, s.get_theme_color("font_color"))
	points.append(points[0])
	s.draw_polyline(points, s.get_theme_color("font_outline_color"), 3.0, true)

func _refresh_key_label() -> void:
	if not is_node_ready() or footer_prompt == null:
		return
	var lbl := footer_prompt.get_node_or_null("Key/Label") as Label
	if lbl:
		(lbl.get_parent() as CanvasItem).visible = not TWFTouch.is_active()
		lbl.text = TWFSkillSlot.key_or(&"interact", "F", "")


func show_discovery(payload: Dictionary) -> void:
	_kill_tweens()
	_dismissing = false
	_idle_bob = false
	_fish_idle = false
	_t = 0.0

	var rarity: int = clampi(int(payload.get("rarity", 0)), 0, 2)
	var stars: int = clampi(int(payload.get("stars", rarity + 1)), 1, _stars.size())
	var border_col := _border_for(rarity)
	var band_col := _band_for(rarity)

	if _card_style:
		_card_style.bg_color = card_bg_color
		_card_style.border_color = border_col
	lower_band.color = band_col
	header_line_l.color = Color(border_col, 0.72)
	header_line_r.color = Color(border_col, 0.72)

	name_label.text = str(payload.get("name", ""))
	fish_icon.texture = payload.get("icon", null)
	rarity_label.text = str(payload.get("rarity_label", "Thường")).to_upper()
	rarity_label.add_theme_color_override("font_color", _rarity_text_for(rarity))

	for i in _stars.size():
		var s := _stars[i]
		s.visible = i < stars
		s.scale = Vector2.ZERO
		s.modulate = Color(1.0, 1.0, 1.0, 0.0)
		s.add_theme_color_override("font_color", star_color)

	back_glow.accent_color = border_col
	back_glow.visible = (rarity >= 2)
	back_glow.modulate.a = 0.0
	back_glow.position = _glow_rest

	sparkles.accent_color = border_col
	sparkles.reset_sparkles()
	sparkles.modulate.a = 0.0

	# Trạng thái đầu trước khi bay vào (có quán tính)
	card.position = _card_rest + Vector2(slide_offset_x, 0.0)
	card.rotation_degrees = enter_tilt_deg
	card.scale = Vector2(0.85, 1.08)
	card.modulate.a = 0.0

	fish_icon.position = _fish_rest
	fish_icon.scale = Vector2.ZERO
	fish_icon.rotation_degrees = -12.0

	header_row.modulate.a = 0.0
	name_label.modulate.a = 0.0
	rarity_label.modulate.a = 0.0
	footer_prompt.modulate.a = 0.0
	flash_overlay.modulate.a = 0.0

	visible = true
	set_process(true)
	_play_enter_animation(stars, rarity >= 2)


func dismiss() -> void:
	if not visible or _dismissing:
		return
	_dismissing = true
	_idle_bob = false
	_fish_idle = false
	_kill_tweens()

	_exit_tween = create_tween()
	# Bước lấy đà (anticipation): lùi nhẹ sang trái
	_exit_tween.set_parallel(true)
	_exit_tween.tween_property(card, "position", _card_rest + Vector2(-28.0, 0.0), 0.11) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_exit_tween.tween_property(card, "rotation_degrees", -3.0, 0.11) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_exit_tween.tween_property(card, "scale", Vector2(0.96, 1.03), 0.11)
	_exit_tween.tween_property(footer_prompt, "modulate:a", 0.0, 0.1)

	# Trượt nhanh ra mép phải + mờ dần
	_exit_tween.chain().set_parallel(true)
	_exit_tween.tween_property(card, "position", _card_rest + Vector2(slide_offset_x, 0.0), 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_exit_tween.tween_property(card, "rotation_degrees", 10.0, 0.26) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_exit_tween.tween_property(card, "modulate:a", 0.0, 0.22)
	_exit_tween.tween_property(sparkles, "modulate:a", 0.0, 0.18)
	if back_glow.visible:
		_exit_tween.tween_property(back_glow, "modulate:a", 0.0, 0.2)

	_exit_tween.chain().tween_callback(func() -> void:
		visible = false
		_dismissing = false
		set_process(false)
	)


func _play_enter_animation(stars: int, is_legendary: bool) -> void:
	_anim_tween = create_tween().set_parallel(true)

	# 1. Thẻ trượt vào vượt vị trí rồi bật lại (quán tính) + nghiêng đàn hồi + co giãn
	_anim_tween.tween_property(card, "position", _card_rest, 0.44) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(card, "modulate:a", 1.0, 0.16)
	_anim_tween.tween_property(card, "rotation_degrees", 0.0, 0.66) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(card, "scale", Vector2(1.05, 0.96), 0.24) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(card, "scale", Vector2.ONE, 0.22).set_delay(0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 2. Ảnh cá bật vào sau thẻ 0.15s rồi bắt đầu lắc lư như đang bơi
	_anim_tween.tween_property(fish_icon, "scale", Vector2(1.16, 1.16), 0.24).set_delay(0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(fish_icon, "scale", Vector2.ONE, 0.14).set_delay(0.39) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(fish_icon, "rotation_degrees", 0.0, 0.30).set_delay(0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_callback(func() -> void: _fish_idle = true).set_delay(0.48)

	# 3. Tiêu đề "LOÀI MỚI" và tên cá hiện lần lượt
	_anim_tween.tween_property(header_row, "modulate:a", 1.0, 0.18).set_delay(0.20)
	_anim_tween.tween_property(name_label, "modulate:a", 1.0, 0.20).set_delay(0.28)

	# 4. Khi thẻ dừng (~0.34s): flash viền + quét ánh sáng chéo + hạt lấp lánh + glow Cực hiếm
	_anim_tween.tween_callback(func() -> void:
		flash_overlay.modulate.a = 0.72
		shine_overlay.trigger_shine(0.55)
	).set_delay(0.34)
	_anim_tween.tween_property(flash_overlay, "modulate:a", 0.0, 0.28).set_delay(0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(sparkles, "modulate:a", 1.0, 0.25).set_delay(0.34)
	if is_legendary:
		_anim_tween.tween_property(back_glow, "modulate:a", 1.0, 0.36).set_delay(0.30)

	# 5. Các ngôi sao độ hiếm bật lần lượt từng ngôi (cách nhau 0.1s) kèm nổ lấp lánh
	for i in stars:
		var delay := 0.38 + float(i) * 0.10
		var star := _stars[i]
		_anim_tween.tween_callback(_on_star_pop.bind(star)).set_delay(delay)
		_anim_tween.tween_property(star, "modulate:a", 1.0, 0.12).set_delay(delay)
		_anim_tween.tween_property(star, "scale", Vector2(1.38, 1.38), 0.14).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_anim_tween.tween_property(star, "scale", Vector2.ONE, 0.12).set_delay(delay + 0.14) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 6. Nhãn độ hiếm + hướng dẫn "[F] Tiếp tục" + nhấp nhô khi đứng yên
	var after_stars := 0.42 + float(stars) * 0.10
	_anim_tween.tween_property(rarity_label, "modulate:a", 1.0, 0.20).set_delay(after_stars)
	_anim_tween.tween_property(footer_prompt, "modulate:a", 1.0, 0.24).set_delay(after_stars + 0.08)
	_anim_tween.tween_callback(func() -> void: _idle_bob = true).set_delay(0.62)


func _on_star_pop(star: Label) -> void:
	star.pivot_offset = star.size * 0.5
	var center_global := star.get_global_rect().get_center()
	var local_in_fx := sparkles.get_global_transform().affine_inverse() * center_global
	sparkles.emit_burst(local_in_fx, star_color, 7)


func _process(delta: float) -> void:
	_t += delta
	if _idle_bob:
		var bob := sin(_t * idle_bob_speed) * idle_bob_px
		card.position = _card_rest + Vector2(0.0, bob)
		back_glow.position = _glow_rest + Vector2(0.0, bob)
	if _fish_idle:
		fish_icon.rotation_degrees = sin(_t * fish_swim_speed) * fish_swim_deg
		fish_icon.position = _fish_rest + Vector2(0.0, cos(_t * fish_swim_speed * 0.85) * 4.0)


func _border_for(rarity: int) -> Color:
	match rarity:
		1: return rare_border
		2: return legendary_border
		_: return common_border


func _band_for(rarity: int) -> Color:
	match rarity:
		1: return rare_band
		2: return legendary_band
		_: return common_band


func _rarity_text_for(rarity: int) -> Color:
	match rarity:
		1: return rare_rarity_text
		2: return legendary_rarity_text
		_: return common_rarity_text


func _kill_tweens() -> void:
	if _anim_tween:
		_anim_tween.kill()
		_anim_tween = null
	if _exit_tween:
		_exit_tween.kill()
		_exit_tween = null
