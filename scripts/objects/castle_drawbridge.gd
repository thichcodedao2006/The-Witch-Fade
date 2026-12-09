@tool
class_name CastleDrawbridge
extends Node3D

## Cầu nâng Mộc Thành nối bờ cao (local Y=0, Z=0) sang bờ thấp (local Y=-height_drop, Z=span_length).
## - Tự dựng chi tiết ván gỗ, nẹp sắt, trụ đá, tời xích và 2 dây xích liên kết động theo góc nâng/hạ.
## - Mặc định hạ sẵn (start_raised = false); hỗ trợ raise()/lower() hoặc lắng nghe cờ WorldState (lower_flag).

signal state_changed(is_raised: bool)

@export_group("Kích thước & Độ nghiêng")
## Khoảng cách ngang từ mép bờ cao tới mép bờ thấp (mét).
@export var span_length: float = 14.0:
	set(v):
		span_length = maxf(4.0, v)
		if is_node_ready():
			_rebuild_bridge()
## Độ chênh cao giữa bờ cao và bờ thấp (mét, 1 ô GridMap = 2.0m).
@export var height_drop: float = 2.0:
	set(v):
		height_drop = maxf(0.0, v)
		if is_node_ready():
			_rebuild_bridge()
## Chiều rộng lòng cầu đi được (mét).
@export var deck_width: float = 5.2:
	set(v):
		deck_width = maxf(2.4, v)
		if is_node_ready():
			_rebuild_bridge()

@export_group("Trạng thái nâng / hạ")
## false = hạ sẵn cho người chơi đi qua; true = nâng lên chắn hào.
@export var start_raised: bool = false
## Góc nâng lên tính từ phương ngang (độ, hướng lên trên).
@export var raised_angle_deg: float = 82.0
## Thời gian xoay cầu khi nâng hoặc hạ (giây).
@export var move_duration: float = 1.6
## Tùy chọn: nếu đặt cờ WorldState, cầu tự hạ xuống khi cờ bật (chỉ có tác dụng khi start_raised = true).
@export var lower_flag: String = ""

var _is_raised: bool = false
var _tween: Tween = null

var _deck_pivot: Node3D = null
var _deck_body: StaticBody3D = null
var _deck_visuals: Node3D = null
var _static_visuals: Node3D = null
var _chains_root: Node3D = null
var _left_winch_anchor: Marker3D = null
var _right_winch_anchor: Marker3D = null
var _left_deck_anchor: Marker3D = null
var _right_deck_anchor: Marker3D = null
var _left_chain_links: Array[MeshInstance3D] = []
var _right_chain_links: Array[MeshInstance3D] = []

var _mat_wood_plank: StandardMaterial3D
var _mat_wood_plank_alt: StandardMaterial3D
var _mat_wood_beam: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_stone_dark: StandardMaterial3D
var _mat_iron: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_rebuild_bridge()

	var want_raised := start_raised
	if not Engine.is_editor_hint() and lower_flag != "":
		if WorldState.is_set(lower_flag):
			want_raised = false
		EventBus.flag_changed.connect(_on_flag_changed)

	set_raised(want_raised, true)


func is_raised() -> bool:
	return _is_raised


func get_lowered_slope_deg() -> float:
	return rad_to_deg(atan2(height_drop, span_length))


func raise(instant: bool = false) -> void:
	set_raised(true, instant)


func lower(instant: bool = false) -> void:
	set_raised(false, instant)


func set_raised(raised: bool, instant: bool = false) -> void:
	_is_raised = raised
	if _deck_pivot == null:
		return

	# Trong không gian local (+Z hướng ra bờ thấp):
	# Xoay quanh +X góc DƯƠNG → đầu +Z chúi xuống (hạ xuống bờ thấp).
	# Xoay quanh +X góc ÂM → đầu +Z dựng đứng lên (nâng lên chắn cổng).
	var target_pitch_rad: float = -deg_to_rad(raised_angle_deg) if raised else atan2(height_drop, span_length)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	if instant or Engine.is_editor_hint() or move_duration <= 0.0:
		_deck_pivot.rotation.x = target_pitch_rad
		_update_chains()
		state_changed.emit(_is_raised)
		return

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_deck_pitch, _deck_pivot.rotation.x, target_pitch_rad, move_duration)
	_tween.tween_callback(func() -> void: state_changed.emit(_is_raised))


func _set_deck_pitch(angle_rad: float) -> void:
	if _deck_pivot != null:
		_deck_pivot.rotation.x = angle_rad
		_update_chains()


func _on_flag_changed(flag_name: String, _value: Variant) -> void:
	if lower_flag != "" and flag_name == lower_flag:
		if WorldState.is_set(lower_flag) and _is_raised:
			lower(false)


# =================== Dựng hình khối & Collision ===================

func _init_materials() -> void:
	var wood_tex := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_BaseColor.png") as Texture2D
	var wood_norm := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_Normal.png") as Texture2D
	var wood_rough := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_Roughness.png") as Texture2D
	var rock_tex := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_BaseColor.png") as Texture2D
	var rock_norm := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_RockTrim_Normal.png") as Texture2D
	var metal_tex := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_MetalOrnaments_BaseColor.png") as Texture2D
	var metal_rough := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_MetalOrnaments_Roughness.png") as Texture2D

	_mat_wood_plank = StandardMaterial3D.new()
	_mat_wood_plank.albedo_color = Color(0.78, 0.59, 0.42, 1.0)
	_mat_wood_plank.albedo_texture = wood_tex
	_mat_wood_plank.normal_enabled = wood_norm != null
	_mat_wood_plank.normal_texture = wood_norm
	_mat_wood_plank.roughness_texture = wood_rough
	_mat_wood_plank.roughness = 0.86
	_mat_wood_plank.uv1_scale = Vector3(1.5, 1.0, 1.0)
	_mat_wood_plank.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	_mat_wood_plank_alt = _mat_wood_plank.duplicate() as StandardMaterial3D
	_mat_wood_plank_alt.albedo_color = Color(0.68, 0.50, 0.35, 1.0)

	_mat_wood_beam = _mat_wood_plank.duplicate() as StandardMaterial3D
	_mat_wood_beam.albedo_color = Color(0.46, 0.33, 0.23, 1.0)

	_mat_stone = StandardMaterial3D.new()
	_mat_stone.albedo_color = Color(0.86, 0.83, 0.77, 1.0)
	_mat_stone.albedo_texture = rock_tex
	_mat_stone.normal_enabled = rock_norm != null
	_mat_stone.normal_texture = rock_norm
	_mat_stone.roughness = 0.9
	_mat_stone.uv1_scale = Vector3(1.5, 1.5, 1.5)
	_mat_stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	_mat_stone_dark = _mat_stone.duplicate() as StandardMaterial3D
	_mat_stone_dark.albedo_color = Color(0.66, 0.63, 0.59, 1.0)

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.24, 0.24, 0.27, 1.0)
	_mat_iron.albedo_texture = metal_tex
	_mat_iron.roughness_texture = metal_rough
	_mat_iron.metallic = 0.72
	_mat_iron.roughness = 0.42
	_mat_iron.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


func _rebuild_bridge() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_left_chain_links.clear()
	_right_chain_links.clear()

	var deck_len := sqrt(span_length * span_length + height_drop * height_drop)
	var half_w := deck_width * 0.5
	var pillar_x := half_w + 0.58

	# 1. Trụ đá & mố cầu cố định ở 2 đầu bờ
	_static_visuals = Node3D.new()
	_static_visuals.name = "Abutments"
	add_child(_static_visuals)

	var abut_body := StaticBody3D.new()
	abut_body.name = "AbutmentCollision"
	abut_body.collision_layer = 1
	abut_body.collision_mask = 0
	_static_visuals.add_child(abut_body)

	# --- Mố bờ cao (phía Mộc Thành, Z ≈ 0, Y = 0) ---
	_add_box(_static_visuals, Vector3(deck_width + 2.2, 3.6, 1.4), Vector3(0.0, -1.84, -0.55), _mat_stone_dark)
	_add_box(_static_visuals, Vector3(deck_width + 2.4, 0.22, 1.1), Vector3(0.0, -0.06, -0.45), _mat_stone)
	# Sàn collision cho mố bờ cao (phẳng tại Y=0, ăn sâu vào đất liền để Ledge Guard không bị hụt tia raycast)
	_add_box_col(abut_body, Vector3(deck_width + 2.2, 0.50, 1.35), Vector3(0.0, -0.25, -0.635))

	# Hai trụ tời đá hai bên đầu bờ cao (giống khối trụ neo xích ở ảnh tham khảo)
	var winch_y := 3.65
	for side in [-1.0, 1.0]:
		var px: float = side * pillar_x
		# Thân trụ đá chính cắm sâu xuống bờ
		_add_box(_static_visuals, Vector3(1.15, 7.2, 1.25), Vector3(px, 1.2, -0.45), _mat_stone)
		# Chân đế mở rộng
		_add_box(_static_visuals, Vector3(1.38, 1.4, 1.48), Vector3(px, -0.55, -0.45), _mat_stone_dark)
		# Mũ trụ trên đỉnh
		_add_box(_static_visuals, Vector3(1.36, 0.34, 1.46), Vector3(px, 4.92, -0.45), _mat_stone_dark)
		_add_box(_static_visuals, Vector3(0.92, 0.35, 1.0), Vector3(px, 5.24, -0.45), _mat_stone)
		# Hộp tời neo dây xích mặt trước trụ (đá viền + trục sắt)
		_add_box(_static_visuals, Vector3(0.74, 0.78, 0.56), Vector3(px, winch_y, 0.24), _mat_stone_dark)
		_add_box(_static_visuals, Vector3(0.84, 0.14, 0.64), Vector3(px, winch_y + 0.36, 0.24), _mat_iron)
		_add_box(_static_visuals, Vector3(0.84, 0.14, 0.64), Vector3(px, winch_y - 0.36, 0.24), _mat_iron)
		_add_cylinder(_static_visuals, 0.14, 0.42, Vector3(px, winch_y, 0.52), Vector3(PI * 0.5, 0.0, 0.0), _mat_iron)
		# Collision cho trụ đá bờ cao
		_add_box_col(abut_body, Vector3(1.3, 5.6, 1.35), Vector3(px, 2.6, -0.45))

	# Trục bản lề sắt dưới mép cầu bờ cao
	_add_cylinder(_static_visuals, 0.12, deck_width + 1.1, Vector3(0.0, -0.22, 0.02), Vector3(0.0, 0.0, PI * 0.5), _mat_iron)

	# --- Mố bờ thấp (phía đất liền, Z = span_length, Y = -height_drop) ---
	var low_y := -height_drop
	_add_box(_static_visuals, Vector3(deck_width + 2.2, 3.6, 1.4), Vector3(0.0, low_y - 1.84, span_length + 0.55), _mat_stone_dark)
	_add_box(_static_visuals, Vector3(deck_width + 2.4, 0.24, 1.1), Vector3(0.0, low_y - 0.08, span_length + 0.45), _mat_stone)
	# Sàn collision cho mố bờ thấp (phẳng tại Y=low_y, ăn sâu vào đất liền để nối kín khe hở với địa hình)
	_add_box_col(abut_body, Vector3(deck_width + 2.2, 0.50, 1.35), Vector3(0.0, low_y - 0.25, span_length + 0.635))

	# Hai trụ đá lùn đón đầu cầu ở bờ thấp (giống 2 cột đá vuông 2 góc đầu cầu trong ảnh)
	for side in [-1.0, 1.0]:
		var px: float = side * pillar_x
		_add_box(_static_visuals, Vector3(1.12, 4.1, 1.18), Vector3(px, low_y - 1.05, span_length + 0.15), _mat_stone)
		_add_box(_static_visuals, Vector3(1.30, 0.28, 1.34), Vector3(px, low_y + 1.10, span_length + 0.15), _mat_stone_dark)
		_add_box(_static_visuals, Vector3(0.55, 0.24, 0.55), Vector3(px, low_y + 1.32, span_length + 0.15), _mat_iron)
		_add_box_col(abut_body, Vector3(1.25, 2.4, 1.25), Vector3(px, low_y + 0.8, span_length + 0.15))

	# Marker neo xích trên 2 trụ tời bờ cao
	_left_winch_anchor = Marker3D.new()
	_left_winch_anchor.name = "LeftWinchAnchor"
	_left_winch_anchor.position = Vector3(-pillar_x, winch_y, 0.56)
	add_child(_left_winch_anchor)

	_right_winch_anchor = Marker3D.new()
	_right_winch_anchor.name = "RightWinchAnchor"
	_right_winch_anchor.position = Vector3(pillar_x, winch_y, 0.56)
	add_child(_right_winch_anchor)

	# 2. Phần sàn cầu nâng xoay quanh trục bản lề (0, 0, 0)
	_deck_pivot = Node3D.new()
	_deck_pivot.name = "DeckPivot"
	add_child(_deck_pivot)

	_deck_visuals = Node3D.new()
	_deck_visuals.name = "DeckVisuals"
	_deck_pivot.add_child(_deck_visuals)

	# Dầm khung gỗ bên dưới mặt cầu
	var full_deck_len := deck_len + 0.45
	var center_z := deck_len * 0.5
	for bx in [-half_w + 0.16, 0.0, half_w - 0.16]:
		_add_box(_deck_visuals, Vector3(0.32, 0.34, full_deck_len), Vector3(bx, -0.32, center_z), _mat_wood_beam)

	# Thành gỗ biên hai bên (cao hơn mặt cầu 0.18m tạo gờ chắc chắn)
	for side in [-1.0, 1.0]:
		_add_box(_deck_visuals, Vector3(0.28, 0.44, full_deck_len), Vector3(side * (half_w + 0.12), -0.04, center_z), _mat_wood_beam)

	# Các tấm ván gỗ ngang tạo vân nổi tự nhiên
	var plank_count := maxi(10, int(round(deck_len / 0.82)))
	var plank_step := deck_len / float(plank_count)
	var plank_z_size := plank_step - 0.045
	for i in plank_count:
		var pz := (float(i) + 0.5) * plank_step
		var mat := _mat_wood_plank if (i % 2 == 0) else _mat_wood_plank_alt
		_add_box(_deck_visuals, Vector3(deck_width, 0.18, plank_z_size), Vector3(0.0, -0.09, pz), mat)

	# 4 thanh nẹp sắt ngang + đinh tán chạy dọc cầu (đúng đặc trưng ảnh mẫu)
	for ratio in [0.08, 0.36, 0.66, 0.92]:
		var sz: float = deck_len * ratio
		_add_box(_deck_visuals, Vector3(deck_width + 0.34, 0.06, 0.22), Vector3(0.0, 0.015, sz), _mat_iron)
		for rx in [-half_w + 0.25, -half_w * 0.35, half_w * 0.35, half_w - 0.25]:
			_add_box(_deck_visuals, Vector3(0.10, 0.09, 0.10), Vector3(rx, 0.035, sz), _mat_iron)

	# Vòng móc sắt gắn dây xích ở gần đầu cầu bờ thấp
	var chain_attach_z := deck_len - 0.95
	for side in [-1.0, 1.0]:
		var ax: float = side * (half_w + 0.14)
		_add_box(_deck_visuals, Vector3(0.32, 0.32, 0.42), Vector3(ax, 0.20, chain_attach_z), _mat_iron)

	_left_deck_anchor = Marker3D.new()
	_left_deck_anchor.name = "LeftDeckAnchor"
	_left_deck_anchor.position = Vector3(-(half_w + 0.14), 0.30, chain_attach_z)
	_deck_pivot.add_child(_left_deck_anchor)

	_right_deck_anchor = Marker3D.new()
	_right_deck_anchor.name = "RightDeckAnchor"
	_right_deck_anchor.position = Vector3(half_w + 0.14, 0.30, chain_attach_z)
	_deck_pivot.add_child(_right_deck_anchor)

	# Collision sàn cầu mượt + 2 lan can vô hình chống rơi xuống hào
	_deck_body = StaticBody3D.new()
	_deck_body.name = "DeckCollision"
	_deck_body.collision_layer = 1
	_deck_body.collision_mask = 0
	_deck_pivot.add_child(_deck_body)

	# Mặt trên BoxShape3D trùng đúng Y = 0 của DeckPivot để nối liền mạch với mố bờ cao (Y=0) và mố bờ thấp (Y=-height_drop)
	# Không thò quá bản lề Z=0 để tránh tạo gờ mặt dựng sau lưng bản lề khiến raycast Ledge Guard đọc nhầm normal tường
	_add_box_col(_deck_body, Vector3(deck_width + 0.3, 0.40, deck_len + 0.10), Vector3(0.0, -0.20, center_z + 0.05))
	# Lan can biên thấp giữ nhân vật không trượt khỏi mép cầu xuống hào
	for side in [-1.0, 1.0]:
		_add_box_col(_deck_body, Vector3(0.32, 1.35, deck_len + 0.2), Vector3(side * (half_w + 0.22), 0.65, center_z))

	# 3. Dây xích sắt động (mắt xích đan chéo 90 độ)
	_chains_root = Node3D.new()
	_chains_root.name = "Chains"
	add_child(_chains_root)

	var link_mesh := BoxMesh.new()
	link_mesh.size = Vector3(0.18, 0.10, 0.42)
	link_mesh.material = _mat_iron

	var links_per_side := 34
	for i in links_per_side:
		var ml := MeshInstance3D.new()
		ml.mesh = link_mesh
		_chains_root.add_child(ml)
		_left_chain_links.append(ml)

		var mr := MeshInstance3D.new()
		mr.mesh = link_mesh
		_chains_root.add_child(mr)
		_right_chain_links.append(mr)


func _update_chains() -> void:
	if _left_winch_anchor == null or _left_deck_anchor == null:
		return
	var l_start := _left_winch_anchor.position
	var l_end := _deck_pivot.transform * _left_deck_anchor.position
	_position_chain(_left_chain_links, l_start, l_end)

	var r_start := _right_winch_anchor.position
	var r_end := _deck_pivot.transform * _right_deck_anchor.position
	_position_chain(_right_chain_links, r_start, r_end)


func _position_chain(links: Array[MeshInstance3D], a: Vector3, b: Vector3) -> void:
	var n := links.size()
	if n == 0:
		return
	var dist := a.distance_to(b)
	# Xích hơi chùng tự nhiên khi hạ cầu, căng thẳng hơn khi nâng lên
	var sag := clampf((dist - 4.0) * 0.045, 0.05, 0.42)
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var p0 := a.lerp(b, t0)
		p0.y -= sin(t0 * PI) * sag
		var p1 := a.lerp(b, t1)
		p1.y -= sin(t1 * PI) * sag
		var mid := (p0 + p1) * 0.5
		var seg_len := p0.distance_to(p1)
		var dir := (p1 - p0).normalized()
		var mi := links[i]
		mi.position = mid
		if dir.length_squared() > 0.0001:
			var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			mi.basis = Basis.looking_at(dir, up_ref)
			if i % 2 == 1:
				mi.rotate_object_local(Vector3.FORWARD, PI * 0.5)
		mi.scale = Vector3(1.0, 1.0, maxf(0.35, seg_len / 0.36))


# =================== Helper tạo mesh & collider ===================

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_cylinder(parent: Node3D, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_box_col(body: StaticBody3D, sz: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
	return cs
