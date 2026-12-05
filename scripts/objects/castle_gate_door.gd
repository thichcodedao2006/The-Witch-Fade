@tool
class_name CastleGateDoor
extends Node3D

## Cửa cổng Mộc Thành 2 cánh gỗ nẹp sắt xoay bản lề vào trong (-Z).
## - Tự động đồng bộ theo cờ WorldState:
##   + Đóng kín khi chưa mở open_flag (moc.castle.entered).
##   + Mở tạm cho Lính canh trẻ chạy vào báo tin khi peek_flag (moc.castle.verifying) bật.
##   + Mở rộng cố định (~96°) khi open_flag (moc.castle.entered) bật.

enum DoorState { CLOSED, PEEKING, OPEN }

signal door_state_changed(new_state: DoorState)

@export_group("Kích thước vòm cổng")
## Tổng bề rộng 2 cánh cửa (khớp vòm Gate_2_Open_01 ≈ 2.85m, dư nhẹ để giấu bản lề trong trụ đá).
@export var total_width: float = 2.98
## Chiều cao cánh cửa gỗ (khớp đỉnh vòm ≈ 4.29m).
@export var door_height: float = 4.38
## Độ dày cánh cửa gỗ.
@export var door_thickness: float = 0.24

@export_group("Đồng bộ WorldState")
## Cờ mở cửa vĩnh viễn sau khi được phép vào thành.
@export var open_flag: String = "moc.castle.entered"
## Cờ mở tạm trong lúc Lính canh chạy vào trình báo Chủ thành.
@export var peek_flag: String = "moc.castle.verifying"
## Góc mở khi mở tạm (độ).
@export var peek_angle_deg: float = 78.0
## Góc mở rộng hoàn toàn (độ).
@export var open_angle_deg: float = 96.0
## Thời gian xoay cửa (giây).
@export var swing_duration: float = 1.0

var _state: DoorState = DoorState.CLOSED
var _tween: Tween = null

var _left_hinge: Node3D = null
var _right_hinge: Node3D = null
var _door_body: StaticBody3D = null
var _door_col: CollisionShape3D = null

var _mat_wood: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_brass: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_rebuild_doors()

	if Engine.is_editor_hint():
		_apply_angle_deg(0.0)
		return

	EventBus.flag_changed.connect(_on_flag_changed)
	if CutsceneDirector != null and CutsceneDirector.has_signal("cutscene_ended"):
		CutsceneDirector.cutscene_ended.connect(_on_cutscene_ended)

	_sync_from_world_state(true)


func get_door_state() -> DoorState:
	return _state


func set_door_state(target: DoorState, instant: bool = false) -> void:
	var prev := _state
	_state = target

	var target_deg := 0.0
	match target:
		DoorState.CLOSED:
			target_deg = 0.0
		DoorState.PEEKING:
			target_deg = peek_angle_deg
		DoorState.OPEN:
			target_deg = open_angle_deg

	# Tắt collision ngay khi bắt đầu mở/hé để Lính canh hoặc người chơi không bị kẹt
	_set_collision_enabled(target == DoorState.CLOSED)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	var current_deg := rad_to_deg(_left_hinge.rotation.y) if _left_hinge != null else 0.0
	if instant or Engine.is_editor_hint() or swing_duration <= 0.0 or is_equal_approx(current_deg, target_deg):
		_apply_angle_deg(target_deg)
		if prev != _state:
			door_state_changed.emit(_state)
		return

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_apply_angle_deg, current_deg, target_deg, swing_duration)
	_tween.tween_callback(func() -> void:
		if prev != _state:
			door_state_changed.emit(_state)
	)


func _on_flag_changed(flag_name: String, _value: Variant) -> void:
	if flag_name == open_flag or flag_name == peek_flag:
		_sync_from_world_state(false)


func _on_cutscene_ended(_cutscene_id: String = "") -> void:
	# Nếu cutscene xác nhận kết thúc mà vẫn chưa được duyệt vào thành → khép cửa lại
	if _state == DoorState.PEEKING and (open_flag == "" or not WorldState.is_set(open_flag)):
		set_door_state(DoorState.CLOSED, false)


func _sync_from_world_state(instant: bool) -> void:
	if open_flag != "" and WorldState.is_set(open_flag):
		set_door_state(DoorState.OPEN, instant)
	elif peek_flag != "" and WorldState.is_set(peek_flag):
		set_door_state(DoorState.PEEKING, instant)
	else:
		set_door_state(DoorState.CLOSED, instant)


func _apply_angle_deg(deg: float) -> void:
	var rad := deg_to_rad(deg)
	if _left_hinge != null:
		_left_hinge.rotation.y = rad
	if _right_hinge != null:
		_right_hinge.rotation.y = -rad


func _set_collision_enabled(on: bool) -> void:
	if _door_body != null:
		_door_body.collision_layer = 1 if on else 0
	if _door_col != null:
		_door_col.set_deferred("disabled", not on)


# =================== Dựng hình khối 2 cánh cửa gỗ nẹp sắt ===================

func _init_materials() -> void:
	var wood_norm := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_Normal.png") as Texture2D
	var wood_rough := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_WoodTrim_Roughness.png") as Texture2D
	var metal_rough := load("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_MetalOrnaments_Roughness.png") as Texture2D

	# Màu vàng đất sáng tự nhiên, giữ vân gỗ qua normal/roughness để không bị tối bệt dưới bóng vòm cổng
	_mat_wood = StandardMaterial3D.new()
	_mat_wood.albedo_color = Color(0.84, 0.66, 0.34, 1.0)
	_mat_wood.normal_enabled = wood_norm != null
	_mat_wood.normal_texture = wood_norm
	_mat_wood.normal_scale = 0.65
	_mat_wood.roughness_texture = wood_rough
	_mat_wood.roughness = 0.78
	_mat_wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	_mat_wood_dark = _mat_wood.duplicate() as StandardMaterial3D
	_mat_wood_dark.albedo_color = Color(0.71, 0.53, 0.25, 1.0)

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.34, 0.31, 0.28, 1.0)
	_mat_iron.roughness_texture = metal_rough
	_mat_iron.metallic = 0.68
	_mat_iron.roughness = 0.44
	_mat_iron.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.95, 0.78, 0.36, 1.0)
	_mat_brass.metallic = 0.80
	_mat_brass.roughness = 0.30
	_mat_brass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


func _rebuild_doors() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var half_w := total_width * 0.5
	var leaf_w := half_w - 0.015

	_left_hinge = Node3D.new()
	_left_hinge.name = "LeftHinge"
	_left_hinge.position = Vector3(-half_w, 0.0, 0.0)
	add_child(_left_hinge)
	_build_leaf(_left_hinge, 1.0, leaf_w)

	_right_hinge = Node3D.new()
	_right_hinge.name = "RightHinge"
	_right_hinge.position = Vector3(half_w, 0.0, 0.0)
	add_child(_right_hinge)
	_build_leaf(_right_hinge, -1.0, leaf_w)

	# Collision liền khối khi cửa đóng (tắt đi khi mở hoặc hé)
	_door_body = StaticBody3D.new()
	_door_body.name = "DoorCollision"
	_door_body.collision_layer = 1
	_door_body.collision_mask = 0
	add_child(_door_body)

	_door_col = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(total_width + 0.1, door_height, door_thickness + 0.22)
	_door_col.shape = shape
	_door_col.position = Vector3(0.0, door_height * 0.5, 0.0)
	_door_body.add_child(_door_col)


func _build_leaf(hinge: Node3D, dir_x: float, leaf_w: float) -> void:
	var center_x := dir_x * (leaf_w * 0.5)

	# 4 tấm ván gỗ dọc ghép thành cánh cửa
	var plank_count := 4
	var plank_w := leaf_w / float(plank_count)
	for i in plank_count:
		var px := dir_x * ((float(i) + 0.5) * plank_w)
		var mat := _mat_wood if (i % 2 == 0) else _mat_wood_dark
		_add_box(hinge, Vector3(plank_w - 0.015, door_height, door_thickness), Vector3(px, door_height * 0.5, 0.0), mat)

	# Khung viền gỗ nổi 2 mặt ngoài/trong
	_add_box(hinge, Vector3(leaf_w, 0.24, door_thickness + 0.08), Vector3(center_x, 0.14, 0.0), _mat_wood_dark)
	_add_box(hinge, Vector3(leaf_w, 0.24, door_thickness + 0.08), Vector3(center_x, door_height * 0.52, 0.0), _mat_wood_dark)
	_add_box(hinge, Vector3(0.16, door_height, door_thickness + 0.08), Vector3(dir_x * 0.08, door_height * 0.5, 0.0), _mat_wood_dark)
	_add_box(hinge, Vector3(0.14, door_height, door_thickness + 0.08), Vector3(dir_x * (leaf_w - 0.07), door_height * 0.5, 0.0), _mat_wood_dark)

	# 3 dải bản lề sắt ngang + đinh tán chạy qua mặt cửa
	for hy in [0.72, 2.05, 3.25]:
		_add_box(hinge, Vector3(leaf_w * 0.92, 0.18, door_thickness + 0.12), Vector3(dir_x * (leaf_w * 0.46), hy, 0.0), _mat_iron)
		# Trục chốt bản lề tròn bên mép tường
		_add_cylinder(hinge, 0.09, 0.34, Vector3(0.0, hy, 0.0), Vector3.ZERO, _mat_iron)
		for rx in [0.22, 0.55, 0.85]:
			_add_box(hinge, Vector3(0.09, 0.09, door_thickness + 0.18), Vector3(dir_x * (leaf_w * rx), hy, 0.0), _mat_iron)

	# Vòng tay nắm / gõ cửa bằng đồng thau ở cả 2 mặt
	var handle_x := dir_x * (leaf_w - 0.28)
	var handle_y := 1.65
	for face_z in [-1.0, 1.0]:
		var z_base: float = face_z * (door_thickness * 0.5 + 0.06)
		_add_box(hinge, Vector3(0.24, 0.24, 0.07), Vector3(handle_x, handle_y, z_base), _mat_iron)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.09
		torus.outer_radius = 0.15
		torus.rings = 10
		torus.ring_segments = 8
		torus.material = _mat_brass
		ring.mesh = torus
		ring.position = Vector3(handle_x, handle_y - 0.12, z_base + face_z * 0.06)
		ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		hinge.add_child(ring)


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
	cm.radial_segments = 8
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi
