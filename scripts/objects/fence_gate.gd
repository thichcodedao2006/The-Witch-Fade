@tool
class_name FenceGate
extends Node3D

## Cổng rào gỗ đóng/mở bằng phím tương tác (E).
## Dùng lại mesh Prop_WoodenFence_Single (dùng chung, không tạo mesh mới) để nhẹ nhất.
## 1 BoxShape chắn lối: bật khi đóng, tắt khi mở. Không dùng _process.

const FENCE_SCENE := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/Prop_WoodenFence_Single.gltf"
const MESH_WIDTH := 2.064   # bề rộng gốc của mesh rào (đo từ file gltf)
const MESH_HEIGHT := 0.81

@export var interactable: Interactable

@export_group("Kích thước")
## Bề rộng khoảng trống cần lấp (khoảng cách giữa 2 cột rào).
@export var gate_width: float = 10.3:
	set(v):
		gate_width = v
		if is_inside_tree(): _build()
## Khớp scale của các đoạn rào trong forest_fence.tscn (x5, y4, z3).
@export var height_scale: float = 4.0:
	set(v):
		height_scale = v
		if is_inside_tree(): _build()
@export var depth_scale: float = 3.0:
	set(v):
		depth_scale = v
		if is_inside_tree(): _build()
## true: 2 cánh mở từ giữa. false: 1 cánh bản lề bên trái.
@export var double_leaf: bool = true:
	set(v):
		double_leaf = v
		if is_inside_tree(): _build()

@export_group("Đóng / mở")
## false: người chơi không bấm E mở được, chỉ mở bằng cờ save_flag (vd. kị sĩ mở cổng).
@export var player_can_toggle: bool = true
@export var open_angle_deg: float = 95.0
@export var swing_duration: float = 0.6
@export var start_open: bool = false
## Cờ WorldState lưu trạng thái mở (true/false). Để trống = không lưu.
@export var save_flag: String = ""
## Cổng chỉ dùng được khi cờ này đã bật (vd. xong quest). Để trống = luôn dùng được.
@export var require_flag: String = ""
@export var open_prompt: String = "Mở cổng"
@export var close_prompt: String = "Đóng cổng"

static var _mesh_cache: Mesh = null

var _is_open := false
var _busy := false
var _side := 1.0            # +1: cánh xoay về -Z, -1: xoay về +Z
var _angle := 0.0
var _tween: Tween
var _gen: Node3D
var _left_hinge: Node3D
var _right_hinge: Node3D
var _col: CollisionShape3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return

	add_to_group(Constants.Groups.INTERACTABLE)
	_is_open = bool(WorldState.get_flag(save_flag, start_open)) if save_flag != "" else start_open
	_apply_angle(open_angle_deg if _is_open else 0.0)
	_set_collision(not _is_open)

	# Cờ save_flag đổi từ nơi khác (thoại, cutscene...) thì cổng tự mở / đóng theo
	if save_flag != "":
		EventBus.flag_changed.connect(_on_flag_changed)

	if interactable:
		interactable.prompt_text = close_prompt if _is_open else open_prompt
		interactable.condition = _can_toggle
		interactable.enabled = player_can_toggle
		interactable.interacted.connect(_on_interacted)
	elif player_can_toggle:
		push_warning("FenceGate '%s': chưa gán interactable" % name)


func is_open() -> bool:
	return _is_open


func set_open(open: bool, by: Node3D = null, instant: bool = false) -> void:
	# Mở ra phía xa người chơi để cánh không quét vào nhân vật
	if open and by:
		_side = 1.0 if to_local(by.global_position).z >= 0.0 else -1.0

	_is_open = open
	if save_flag != "" and not Engine.is_editor_hint():
		WorldState.set_flag(save_flag, open)
	if interactable:
		interactable.prompt_text = close_prompt if open else open_prompt

	if open:
		_set_collision(false)   # tắt chắn lối ngay khi bắt đầu mở

	var target := open_angle_deg * _side if open else 0.0
	if _tween and _tween.is_valid():
		_tween.kill()

	if instant or swing_duration <= 0.0:
		_apply_angle(target)
		_on_swing_done()
		return

	_busy = true   # condition = false -> Interactor tự ẩn gợi ý, xong tự hiện lại chữ mới
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_apply_angle, _angle, target, swing_duration)
	_tween.tween_callback(_on_swing_done)


func _on_interacted(by: Node3D) -> void:
	if player_can_toggle and not _busy:
		set_open(not _is_open, by)


func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == save_flag and bool(value) != _is_open:
		set_open(bool(value))


func _can_toggle() -> bool:
	if _busy or not player_can_toggle:
		return false
	return require_flag == "" or WorldState.is_set(require_flag)


func _on_swing_done() -> void:
	_busy = false
	if not _is_open:
		_set_collision(true)   # chỉ chắn lại khi đã khép xong


func _apply_angle(deg: float) -> void:
	_angle = deg
	var rad := deg_to_rad(deg)
	if _left_hinge:
		_left_hinge.rotation.y = rad
	if _right_hinge:
		_right_hinge.rotation.y = -rad


func _set_collision(on: bool) -> void:
	if _col:
		_col.set_deferred("disabled", not on)


# ------------------------------------------------ dựng hình (chạy 1 lần)

func _build() -> void:
	if _gen:
		_gen.free()
	_gen = Node3D.new()
	_gen.name = "_Generated"
	add_child(_gen)   # không set owner -> không lưu vào .tscn

	var mesh := _get_fence_mesh()
	if mesh == null:
		push_warning("FenceGate: không lấy được mesh rào")
		return

	var leaf_w := gate_width * 0.5 if double_leaf else gate_width
	_left_hinge = _make_leaf(mesh, -gate_width * 0.5, 1.0, leaf_w)
	_right_hinge = _make_leaf(mesh, gate_width * 0.5, -1.0, leaf_w) if double_leaf else null

	# 1 hộp va chạm duy nhất chắn cả khoảng trống (layer 1 = world)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_gen.add_child(body)
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	var h := MESH_HEIGHT * height_scale
	box.size = Vector3(gate_width, h, 0.25 * depth_scale)
	_col.shape = box
	_col.position = Vector3(0.0, h * 0.5, 0.0)
	body.add_child(_col)

	_apply_angle(_angle)


func _make_leaf(mesh: Mesh, hinge_x: float, dir_x: float, leaf_w: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = Vector3(hinge_x, 0.0, 0.0)
	_gen.add_child(hinge)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh   # dùng chung 1 mesh, không nhân bản
	mi.position = Vector3(dir_x * leaf_w * 0.5, 0.0, 0.0)
	mi.scale = Vector3(leaf_w / MESH_WIDTH, height_scale, depth_scale)
	hinge.add_child(mi)
	return hinge


static func _get_fence_mesh() -> Mesh:
	if _mesh_cache:
		return _mesh_cache
	var ps := load(FENCE_SCENE) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var found: MeshInstance3D = inst as MeshInstance3D
	if found == null:
		var list := inst.find_children("*", "MeshInstance3D", true, false)
		if list.size() > 0:
			found = list[0]
	if found:
		_mesh_cache = found.mesh
	inst.free()
	return _mesh_cache
