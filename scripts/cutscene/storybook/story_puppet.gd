@tool
class_name StoryPuppet
extends Node2D

## Con rối giấy (kiểu múa rối bóng) dùng trong tranh của Sổ chuyện.
## Mỗi bộ phận là một Sprite2D con (ảnh cắt trong assets/cutscenes/storybook/03_Roi, vẽ ở 8 px / đơn vị).
## Script tính vị trí/góc từng khớp từ các góc tư thế bên dưới (cùng quy ước với bản video):
##   - góc tay/chân: 0 = buông thẳng xuống, dương = đưa về phía trước mặt.
##   - torso / head: 0 = thẳng đứng, dương = cúi về phía trước.
## Mọi góc có thể key trong AnimationPlayer. Gốc node = hông; bật snap_to_ground để chân chạm ground_y.

const K := 8.0   ## pixel ảnh trên mỗi đơn vị khung xương

@export_group("Vị trí")
## Số pixel (trong tranh 1000×920) trên mỗi đơn vị khung xương. Người cao khoảng 96 đơn vị.
@export var unit_px := 5.0:
	set(v):
		unit_px = v
		_changed()
## 1 = quay mặt sang phải, -1 = quay sang trái.
@export_enum("Trái:-1", "Phải:1") var face := 1:
	set(v):
		face = v
		_changed()
## Tự đặt độ cao để bàn chân thấp nhất chạm ground_y.
@export var snap_to_ground := true:
	set(v):
		snap_to_ground = v
		_changed()
@export var ground_y := 792.0:
	set(v):
		ground_y = v
		_changed()

@export_group("Tư thế")
@export_range(-90, 90) var torso := 0.0:
	set(v):
		torso = v
		_changed()
@export_range(-90, 90) var head := 0.0:
	set(v):
		head = v
		_changed()
@export_range(-180, 180) var arm_back_1 := 8.0:
	set(v):
		arm_back_1 = v
		_changed()
@export_range(-180, 180) var arm_back_2 := 10.0:
	set(v):
		arm_back_2 = v
		_changed()
@export_range(-180, 180) var arm_front_1 := -6.0:
	set(v):
		arm_front_1 = v
		_changed()
@export_range(-180, 180) var arm_front_2 := 12.0:
	set(v):
		arm_front_2 = v
		_changed()
@export_range(-180, 180) var leg_back_1 := -6.0:
	set(v):
		leg_back_1 = v
		_changed()
@export_range(-180, 180) var leg_back_2 := 4.0:
	set(v):
		leg_back_2 = v
		_changed()
@export_range(-180, 180) var leg_front_1 := 8.0:
	set(v):
		leg_front_1 = v
		_changed()
@export_range(-180, 180) var leg_front_2 := 4.0:
	set(v):
		leg_front_2 = v
		_changed()
## Tên biểu cảm mắt (khớp key trong head_textures): open, down...
@export var eyes := &"open": set = _set_eyes
## Ngồi: áo choàng ngắn lại (nếu có).
@export var sit := false:
	set(v):
		sit = v
		_changed()

## Đang nói: miệng mấp máy (đổi giữa ảnh đầu thường và ảnh đầu "_talk").
@export var talking := false:
	set(v):
		talking = v
		_set_eyes(eyes)
## Dấu ấn khế ước phát sáng trên ngực (0..1).
@export_range(0, 1) var mark := 0.0:
	set(v):
		mark = v
		_changed()
## Cuộn sắc lệnh trên tay trước: -1 = không cầm, 0 = cuộn lại, 1 = mở hết.
@export_range(-1, 1) var scroll := -1.0:
	set(v):
		scroll = v
		_changed()
## Áo choàng xoè rộng (gió phép).
@export_range(0, 10) var flare := 0.0:
	set(v):
		flare = v
		_changed()

@export_group("Đi bộ")
## Bật: chân tay tự đánh theo nhịp bước (ghi đè góc tay chân).
@export var walking := false:
	set(v):
		walking = v
		_changed()
## Tốc độ pha bước (rad/giây). 4.2 ≈ bước chậm của lính tuần.
@export var walk_rate := 4.2
@export var walk_amp := 0.9
## Tự trôi ngang khi đi (pixel/giây, dấu theo hướng mặt). 0 = để AnimationPlayer lo vị trí.
@export var walk_speed := 0.0

@export_group("Ảnh")
@export var head_textures: Dictionary = {}
@export var cloak_texture: Texture2D
@export var cloak_sit_texture: Texture2D
## Độ tối của tay chân phía sau.
@export var back_shade := 0.72

var _phase := 0.0
var _talk_t := 0.0
var _mouth_open := false

func _ready() -> void:
	_set_eyes(eyes)
	_update()

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if talking:
		_talk_t += dt
		if _talk_t > 0.09:
			_talk_t = 0.0
			_mouth_open = not _mouth_open
			_set_eyes(eyes)
	elif _mouth_open:
		_mouth_open = false
		_set_eyes(eyes)
	if walking:
		_phase += walk_rate * dt
		if walk_speed != 0.0:
			position.x += walk_speed * face * dt
		_update()

func _changed() -> void:
	if is_node_ready():
		_update()

func _set_eyes(v: StringName) -> void:
	eyes = v
	if not is_node_ready():
		return
	var b := _body()
	var h: Sprite2D = (b.get_node_or_null(^"Head") as Sprite2D) if b else null
	if h == null:
		return
	var key := String(v)
	if talking and _mouth_open and head_textures.has(key + "_talk"):
		key += "_talk"
	if head_textures.has(key):
		h.texture = head_textures[key]

## Hướng chi: 0 = xuống (+y), dương = về phía trước (+x).
func _body() -> Node2D:
	var b := get_node_or_null(^"Group/Body") as Node2D
	return b if b else get_node_or_null(^"Body") as Node2D

static func _dn(a: float) -> Vector2:
	var r := deg_to_rad(a)
	return Vector2(sin(r), cos(r))

func _pose() -> Dictionary:
	var p := {"aB1": arm_back_1, "aB2": arm_back_2, "aF1": arm_front_1, "aF2": arm_front_2,
		"lB1": leg_back_1, "lB2": leg_back_2, "lF1": leg_front_1, "lF2": leg_front_2}
	if walking and not Engine.is_editor_hint():
		var s := sin(_phase)
		var c2 := cos(_phase)
		var amp := walk_amp
		p.lF1 = 24.0 * s * amp; p.lF2 = maxf(0.0, 28.0 * c2) * amp + 4.0
		p.lB1 = -24.0 * s * amp; p.lB2 = maxf(0.0, -28.0 * c2) * amp + 4.0
		p.aF1 = -16.0 * s * amp; p.aF2 = 18.0
		p.aB1 = 16.0 * s * amp; p.aB2 = 18.0
	return p

func _update() -> void:
	var body := _body()
	if body == null:
		return
	var p := _pose()
	var T := deg_to_rad(torso)
	var tr := func(q: Vector2) -> Vector2: return q.rotated(T)
	var neck: Vector2 = tr.call(Vector2(0, -30))
	var sh_f: Vector2 = tr.call(Vector2(1.2, -27))
	var sh_b: Vector2 = tr.call(Vector2(-1.2, -27.5))
	var hip_b := Vector2(-1.2, -0.5)
	var hip_f := Vector2(1.2, 0.5)
	var arm := func(sh: Vector2, a1: float, a2: float) -> Array:
		var el: Vector2 = sh + _dn(a1) * 14.5
		var wr: Vector2 = el + _dn(a1 + a2) * 13.5
		return [sh, el, wr, a1 + a2]
	var leg := func(hp: Vector2, a1: float, a2: float) -> Array:
		var kn: Vector2 = hp + _dn(a1) * 21.5
		var an: Vector2 = kn + _dn(a1 - a2) * 21.0
		return [hp, kn, an, a1 - a2]
	var AB: Array = arm.call(sh_b, p.aB1, p.aB2)
	var AF: Array = arm.call(sh_f, p.aF1, p.aF2)
	var LB: Array = leg.call(hip_b, p.lB1, p.lB2)
	var LF: Array = leg.call(hip_f, p.lF1, p.lF2)

	body.scale = Vector2(face * unit_px / K, unit_px / K)
	if snap_to_ground:
		position.y = ground_y - (maxf(LB[2].y, LF[2].y) + 2.8) * unit_px

	_place(body, "ArmB", AB[0], -p.aB1)
	_place(body, "ForeB", AB[1], -AB[3])
	_place(body, "ThighB", LB[0], -p.lB1)
	_place(body, "ShinB", LB[1], -LB[3])
	_place(body, "ThighF", LF[0], -p.lF1)
	_place(body, "ShinF", LF[1], -LF[3])
	_place(body, "ArmF", AF[0], -p.aF1)
	_place(body, "ForeF", AF[1], -AF[3])
	_place(body, "PinF", sh_f, 0.0)
	_place(body, "TorsoBack", Vector2.ZERO, torso)
	_place(body, "TorsoFront", Vector2.ZERO, torso)
	_place(body, "Head", neck, torso + head)
	_place(body, "Spear", AB[2], 0.0)
	_place(body, "Shield", AF[2] + Vector2(1.5, 0), 0.0)
	var cloak := body.get_node_or_null(^"Cloak") as Sprite2D
	if cloak:
		cloak.texture = cloak_sit_texture if sit and cloak_sit_texture else cloak_texture
		cloak.position = (neck - Vector2(0, -30)) * K
		cloak.scale = Vector2(1.0 + flare * 0.06, 1.0)
	var mk := body.get_node_or_null(^"Mark") as CanvasItem
	if mk:
		mk.visible = mark > 0.01
		mk.modulate.a = mark
		(mk as Node2D).rotation_degrees = torso
	var sc_c := body.get_node_or_null(^"ScrollClosed") as Node2D
	var sc_o := body.get_node_or_null(^"ScrollOpen") as Node2D
	if sc_c and sc_o:
		sc_c.visible = scroll >= 0.0 and scroll < 0.05
		sc_o.visible = scroll >= 0.05
		sc_c.position = AF[2] * K
		sc_o.position = AF[2] * K
		sc_o.scale = Vector2(1.0, (3.0 + 19.0 * maxf(scroll, 0.0)) / 22.0)
	for n in ["ArmB", "ForeB", "ThighB", "ShinB"]:
		var s := body.get_node_or_null(n) as CanvasItem
		if s:
			s.self_modulate = Color(back_shade, back_shade, back_shade)

func _place(body: Node2D, n: String, pos: Vector2, deg: float) -> void:
	var s := body.get_node_or_null(n) as Node2D
	if s:
		s.position = pos * K
		s.rotation_degrees = deg
