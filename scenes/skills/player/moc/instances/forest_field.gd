# res://scenes/skills/player/moc/instances/forest_field.gd
class_name ForestField
extends SkillEntity

## Vùng rừng gai MOC-09 quanh chân người chơi. ForestBurstSkill sinh ra lúc hai tay áp đất (nghi thức).
##  1. begin():      thảm cỏ và khe nứt lan từ chân ra, gai và bụi cỏ nhú lên khi tầm lan chạm tới.
##  2. set_charge(): mỗi mức gồng: lan tới bán kính mới, vành thân gai cũ rút xuống, vành mới mọc.
##  3. burst():      mọi gai đâm hết cỡ (vọt quá đà rồi giật về). Quái trong vùng: sát thương + Choáng +
##                   Quấn quanh + Độc. Quái thường bị gai xiên, nhấc khỏi mặt đất và giữ tại chỗ; quái ở
##                   khoảng trước mặt người chơi (phía camera) vẫn trúng và bị giữ, nhưng không vẽ gai xiên
##                   để nhìn gọn. Boss / mini-boss chỉ choáng. Vành gai chặn quái và đạn của quái.
##  4. Sau tree_delay một số thân lớn hóa cây, xòe tán. Thân / tán che người chơi hay quái thì vẽ thưa đi.
##  5. Dây hút: mỗi con bị choáng nối một dây về người chơi (trạng thái drain_status: trừ máu, hồi máu).
##     Dây đứt khi quái hết choáng / chết, hoặc người chơi ra khỏi mép rừng quá drain_leash.
##  6. crush() (nhấn lại phím) hoặc sắp hết zone_time: dây giật căng, gai chạy từ vành vào tâm rồi đâm mọi
##     quái trong rừng. Sau đó lá vàng rồi nâu, rụng; hết wither_time thì tất cả rút xuống đất, tự xóa.
## Thế giới bị giữ (Viêm Đế, cutscene) thì đồng hồ của rừng cũng dừng, khớp với Choáng trên quái.
## Phía trước người chơi chỉ có gai nhỏ, thấp hơn chân nên không che.
##
## Hình: assets/vfx/moc/MOC-09/spritesheets_idx (sheet bảng màu). Mấy trăm gai và cỏ gom vào 4 MultiMesh
## (4 lần vẽ), chuyển động nằm trong shader; script chỉ ghi mốc thời gian.
## Số liệu: ForestBurstSkillData.

signal faded
## Bắt đầu siết: seconds giây nữa thì gai đâm.
signal crush_started(seconds: float)
## Gai vừa siết xong.
signal crushed

enum Layer { BIG, MID, SMALL, CANOPY }

@export var fx_frames: SpriteFrames
@export var pixel_size := 0.0234375

@export_group("Vật liệu (bảng màu)")
## Theo thứ tự Layer: thân lớn, thân vừa, gai nhỏ + cỏ, tán cây.
@export var layer_materials: Array[ShaderMaterial] = []
@export var ground_material: ShaderMaterial
@export var ground_height := 0.03
## Đất văng lúc gai đâm lên.
@export var clod_texture: Texture2D

@export_group("Mọc")
## Tầm lan (m) trong lúc nghi thức, trước khi gồng.
@export var ritual_reach := 2.4
## Tốc độ lan (m/s).
@export var spread_speed := 5.0
## Không có gai trong khoảng này quanh chân người chơi (m).
@export var clear_radius := 1.1
## Số gai thấp / gai nhỏ phía trước / bụi cỏ mỗi m².
@export var low_density := 2.5
@export var front_density := 3.3
@export var grass_density := 3.2
## Khoảng cách thân trên vành ngoài / vành trong / gai nhỏ ở mép phía trước (m).
@export var outer_spacing := 0.54
@export var inner_spacing := 0.44
@export var front_rim_spacing := 0.27

@export_group("Xiên quái")
## Quái thường bị nhấc lên chừng này mét (hất vọt thêm lift_toss rồi rơi lại).
@export var lift_height := 0.72
@export var lift_toss := 0.55

@export_group("Hóa cây, héo")
@export var tree_delay := 0.9
## Từ lúc siết tới lúc rừng rút xuống đất (giây).
@export var wither_time := 1.3
@export var sink_time := 0.75

@export_group("Tường gai")
## Quái bị giữ cách tường chừng này (m) ở phía nó đang đứng.
@export var wall_pad := 0.45
## Đạn của quái đi vào dải [r − 0,7, r + 0,4] thì bị chặn.
@export var wall_height := 5.0

const NEVER := 10000.0
## Màu dây lúc giật căng [mid, main, core].
const TAUT_COLORS := [Color("#FFF7A8"), Color("#FFF7A8"), Color("#FFFFFF")]
## Quái bị dây kéo nhích về phía người chơi chừng này mét lúc giật căng.
const TUG := 0.3
const CAPACITY: Array[int] = [420, 420, 1100, 48]
## Nửa cạnh ô gốc (trước khi cắt viền) của từng sheet, xem spritesheets_idx/layout.json.
const HALF_CELL: Array[float] = [114.0, 70.0, 25.0, 72.0]
## Tâm ô so với gốc gai (pixel, y hướng lên). Thứ tự ô: kiểu × 2 + (0 ngả phải, 1 ngả trái).
## BIG: 5 kiểu trơ, 5 kiểu có lá, 2 kiểu xiên. MID: 3 trơ, 3 có lá.
## SMALL: 3 gai thấp, 3 có lá, 4 gai nhỏ, 4 có lá, rồi 8 bụi cỏ.
const OFF_BIG: Array[Vector2] = [
	Vector2(37, 62), Vector2(-36, 62), Vector2(21.5, 62), Vector2(-22.5, 62), Vector2(2, 105), Vector2(-2, 105),
	Vector2(26.5, 46), Vector2(-28.5, 45), Vector2(46, 40), Vector2(-45, 40), Vector2(39, 64), Vector2(-37, 70),
	Vector2(25.5, 66), Vector2(-22.5, 63), Vector2(2, 109), Vector2(-2, 107), Vector2(29.5, 53), Vector2(-28.5, 48),
	Vector2(50, 41), Vector2(-45, 46), Vector2(25.5, 46), Vector2(-23.5, 46), Vector2(31, 20), Vector2(-29, 20)]
const OFF_MID: Array[Vector2] = [
	Vector2(26.5, 13), Vector2(-25.5, 12), Vector2(15.5, 13), Vector2(-14.5, 13), Vector2(6, 55), Vector2(-5, 55),
	Vector2(28.5, 15), Vector2(-27.5, 22), Vector2(17.5, 18), Vector2(-18.5, 17), Vector2(9, 59), Vector2(-8, 65)]
const OFF_SMALL: Array[Vector2] = [
	Vector2(8, 5), Vector2(-8, 5), Vector2(8, 4), Vector2(-3, 4), Vector2(6, 17), Vector2(-6, 19),
	Vector2(11, 9), Vector2(-8, 13), Vector2(8, 12), Vector2(-5, 12), Vector2(9, 21), Vector2(-6, 21),
	Vector2(5, -5), Vector2(-3, -5), Vector2(1, -6), Vector2(0, -6), Vector2(1, 6), Vector2(1, 3), Vector2(2.5, -12), Vector2(-1.5, -12),
	Vector2(8, 4), Vector2(-5, 3), Vector2(5, 0), Vector2(-3, 1), Vector2(1, 9), Vector2(-1, 9), Vector2(7.5, -3), Vector2(-6.5, -3),
	Vector2(0, -12), Vector2(0, -10), Vector2(0, -11), Vector2(0, -13), Vector2(1, -13), Vector2(1, -14), Vector2(-1, -14), Vector2(1, -14)]
const OFFSETS := [OFF_BIG, OFF_MID, OFF_SMALL]
## Chỗ đặt tán chính (gần ngọn) và tán phụ (giữa thân) của 5 kiểu thân lớn × 2 chiều, pixel so với gốc.
const TIP: Array[Vector2] = [
	Vector2(85.5, 148.2), Vector2(-85.5, 148.2), Vector2(63.2, 143.6), Vector2(-63.2, 143.6), Vector2(12.3, 182.2),
	Vector2(-12.3, 182.2), Vector2(67.6, 129.3), Vector2(-67.6, 129.3), Vector2(99.5, 130.9), Vector2(-99.5, 130.9)]
const BRANCH: Array[Vector2] = [
	Vector2(57.3, 108.1), Vector2(-57.3, 108.1), Vector2(51.4, 100.1), Vector2(-51.4, 100.1), Vector2(15.1, 129.8),
	Vector2(-15.1, 129.8), Vector2(56.4, 88.8), Vector2(-56.4, 88.8), Vector2(67.3, 96.7), Vector2(-67.3, 96.7)]
const PIERCE := 20                           # ô đầu tiên của gai xiên trong sheet BIG
const TINY := 12
const GRASS := 28
const CANOPY_STAGES := 9
## Phần chiều cao nhú lên lúc gồng: thân lớn, thân vừa, gai thấp, gai nhỏ và cỏ.
const SPROUT_BIG := 0.36
const SPROUT_MID := 0.55
const SPROUT_LOW := 0.8

var _d: ForestBurstSkillData
var _r := 3.0
var _charge := 1
var _reach := 0.0
var _target_reach := 0.0
var _now := 0.0
var _impact := NEVER
var _burst := false
var _fading := false
var _crush_from := NEVER                      # lúc bắt đầu giật dây
var _crush_at := NEVER                        # lúc gai siết đâm
var _crushed := false
var _end_at := NEVER
var _next_fade_check := 0.0
var _side := Vector3.RIGHT                    # phải màn hình, trên mặt đất
var _toward := Vector3.BACK                   # về phía camera, trên mặt đất
var _meshes: Array[MultiMesh] = []
var _mats: Array[ShaderMaterial] = []
var _ground_mat: ShaderMaterial
var _items: Array[Dictionary] = []            # mỗi gai / cỏ / tán: {layer, i, p, e, ek, top, seen, …}
var _pending: Array[Dictionary] = []          # chưa nhú, xếp theo khoảng cách
var _rim: Array[Dictionary] = []              # vành gai của mức gồng hiện tại
var _tall: Array[Dictionary] = []             # thân lớn và tán: xét che khuất
var _held: Array[Dictionary] = []             # quái đang bị giữ: {e, base, lift, gravity}
var _drains: Array[Dictionary] = []           # dây hút: {e, line, kept (đang giữ mạng), wave, px (cỡ gốc của dây)}
var _sides: Dictionary = {}                   # instance_id quái → true: ở trong vùng
var _heights: Dictionary = {}                 # ô 0,8 m → cao độ đất (null: vực / vách)

func _ready() -> void:
	_d = data as ForestBurstSkillData
	var cam := get_viewport().get_camera_3d()
	if cam:
		var t := cam.global_basis.z
		t.y = 0.0
		if t.length() > 0.01:
			_toward = t.normalized()
	_side = Vector3.UP.cross(_toward).normalized()
	_build_layers()
	if _d == null:                             # ShaderPrewarm dựng mẫu lúc màn hình tải
		_show_for_prewarm()

# =================== API cho ForestBurstSkill ===================

## Hai tay áp đất: cỏ, khe nứt và gai bắt đầu lan ra.
func begin() -> void:
	if _d == null:
		return
	_target_reach = ritual_reach
	_scatter(_d.get_max_radius(level))

## Lên mức gồng: lan tới bán kính mới, vành cũ rút, vành mới mọc.
func set_charge(charge: int) -> void:
	if _burst or _d == null:
		return
	_r = _d.get_radius(level, charge)
	_target_reach = _r
	for it in _rim:
		_pending.erase(it)
		it.top = 0.0
		it.e = -maxf(_now, 0.001) if it.e < NEVER else NEVER       # e < 0: rút xuống từ mốc −e
		_write(it)
	_rim.clear()
	_plant_rim()
	_set_ground(&"rim_on", 1.0)

## Gai đâm lên ở mức gồng charge. Trả về số quái trúng đòn.
func burst(charge: int) -> int:
	if _burst or _d == null:
		return 0
	_burst = true
	_r = _d.get_radius(level, charge)
	_charge = charge
	_impact = _now
	_reach = _r
	_sprout()
	for it in _pending:                          # ngoài bán kính của mức này: không mọc
		it.top = 0.0
		_write(it)
	_pending.clear()
	_set_all(&"impact", _impact)
	_set_ground(&"radius", _r)
	var targets := _strike(charge)
	_clear_in_front_of(targets)
	_grow_trees(targets)
	_throw_dirt()
	return targets.size()

## Nhấn siết được không (rừng đã bùng, chưa siết).
func can_crush() -> bool:
	return _impact < NEVER and _crush_from >= NEVER and not _fading and _now - _impact >= _d.crush_ready_time

## Phần thời gian còn nhấn siết được (1 → 0).
func get_crush_ratio() -> float:
	return clampf(1.0 - (_now - _impact) / _auto_crush_age(), 0.0, 1.0) if can_crush() else 0.0

## Dây giật căng, gai chạy vào tâm; hết nhịp lấy đà thì _crush_strike().
func crush() -> void:
	if not can_crush():
		return
	var windup := _d.crush_windup_no_drain if _drains.is_empty() else _d.crush_windup
	_crush_from = _now
	_crush_at = _now + windup
	_grow_crush_rings(windup)
	crush_started.emit(windup)

## Người chơi chết / skill bị hủy trước khi bùng: gai rút xuống, xóa.
func abort() -> void:
	_burst = true
	fade()

func fade() -> void:
	if _fading:
		return
	_fading = true
	_set_all(&"end_at", _now)
	_release_all()
	await wait(sink_time)
	faded.emit()
	queue_free()

func get_radius() -> float:
	return _r

func _exit_tree() -> void:
	_release_all()

# =================== Mỗi frame ===================

func _process(delta: float) -> void:
	if _is_paused():
		return
	_now += delta
	_set_all(&"now", _now)
	if not _burst:
		_reach = minf(_target_reach, _reach + spread_speed * delta)
		_sprout()
	_set_ground(&"reach", _reach)
	if _impact >= NEVER or _fading:
		return
	if _now >= _next_fade_check:
		_next_fade_check = _now + 0.1
		_thin_covering()
	if _now >= _end_at:
		fade()

func _physics_process(_delta: float) -> void:
	if _impact >= NEVER or _fading or _is_paused():
		return
	if _now - _impact >= _auto_crush_age():
		crush()
	_hold_enemies()
	_update_drains()
	if not _crushed and _now >= _crush_at:
		_crush_strike()
	_hold_wall()
	_block_projectiles()

## Thế giới bị giữ sau khi rừng bùng: quái và Choáng đứng yên thì rừng cũng đứng yên.
func _is_paused() -> bool:
	return _impact < NEVER and CutsceneDirector.is_world_held()

## Tự siết khi rừng bùng được chừng này giây: gai đâm ngay trước khi quái hết choáng.
func _auto_crush_age() -> float:
	return maxf(_d.get_zone_time(level) - _d.crush_windup - 0.05, _d.crush_ready_time)

# =================== Dựng lớp vẽ ===================

func _build_layers() -> void:
	for l in layer_materials.size():
		var mat := layer_materials[l].duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"px_size", pixel_size)
		mat.set_shader_parameter(&"half_cell", HALF_CELL[l])
		mat.set_shader_parameter(&"tree_delay", tree_delay)
		_mats.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = CAPACITY[l]
		mm.visible_instance_count = 0
		_meshes.append(mm)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-11, -4, -11), Vector3(22, 14, 22))     # shader dời đỉnh khỏi quad gốc
		add_child(node)
	if ground_material:
		_ground_mat = ground_material.duplicate() as ShaderMaterial
		_ground_mat.set_shader_parameter(&"px_size", pixel_size)
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 16.0
		var g := MeshInstance3D.new()
		g.mesh = plane
		g.material_override = _ground_mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		g.basis = Basis(_side, Vector3.UP, _toward)
		g.position = Vector3.UP * ground_height
	_set_all(&"impact", NEVER)
	_set_all(&"wilt_at", NEVER)
	_set_all(&"end_at", NEVER)

func _set_all(param: StringName, value: float) -> void:
	for m in _mats:
		m.set_shader_parameter(param, value)
	_set_ground(param, value)

func _set_ground(param: StringName, value: float) -> void:
	if _ground_mat:
		_ground_mat.set_shader_parameter(param, value)

## Thêm một hình vào lớp. x: phải màn hình, z: về phía camera (m, so với tâm). null: chỗ đó không có đất.
func _add(layer: Layer, cell: int, x: float, z: float, sprout: float, off: Vector2, delay := 0.0) -> Dictionary:
	var mm := _meshes[layer]
	var i := mm.visible_instance_count
	if i >= mm.instance_count:
		return {}
	var p := _side * x + _toward * z
	var y: Variant = _height_at(p)
	if y == null:
		return {}
	p.y = y
	mm.visible_instance_count = i + 1
	mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	mm.set_instance_custom_data(i, Color(cell, off.x, off.y, delay))
	var it := {layer = layer, i = i, cell = cell, p = p, x = x, z = z, d = Vector2(x, z).length(),
		e = NEVER, ek = sprout, top = 1.0, seen = 1.0}
	_items.append(it)
	_write(it)
	return it

func _add_thorn(layer: Layer, cell: int, x: float, z: float, sprout: float) -> Dictionary:
	var off: Vector2 = OFFSETS[layer][cell]
	var it := _add(layer, cell, x, z, sprout, off, Vector2(x, z).length() / 5.0 * 0.12)
	if not it.is_empty():
		_pending.append(it)
	return it

func _write(it: Dictionary) -> void:
	_meshes[it.layer].set_instance_color(it.i, Color(it.e, it.ek, it.top, it.seen))

## Cho nhú những gai tầm lan vừa chạm tới.
func _sprout() -> void:
	var n := 0
	for it in _pending:
		if it.d > _reach:
			break
		it.e = _now + randf() * 0.08
		_write(it)
		n += 1
	if n > 0:
		_pending = _pending.slice(n)

func _sort_pending() -> void:
	_pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)

# =================== Bố cục ===================

## Khoảng trước mặt người chơi (phía camera): chỉ mọc gai nhỏ.
static func is_front(x: float, z: float, margin := 0.0) -> bool:
	return z > -0.35 and absf(x) < 1.5 + margin + z * 0.75

static func _pick(kinds: int, leafy_chance: float, side: int) -> int:
	return (randi() % kinds + (kinds if randf() < leafy_chance else 0)) * 2 + side

## Gai thấp, gai nhỏ và cỏ rải khắp vùng tới bán kính lớn nhất; nhú dần theo tầm lan.
func _scatter(max_r: float) -> void:
	for i in roundi(PI * max_r * max_r * low_density):
		var p := _random_point(max_r - 0.3)
		if p.length() < clear_radius or is_front(p.x, p.y, 0.2):
			continue
		if randf() > 0.7 and p.y < -1.1:
			_add_thorn(Layer.MID, _pick(3, 0.42, i % 2), p.x, p.y, SPROUT_MID)
		else:
			_add_thorn(Layer.SMALL, _pick(3, 0.3, i % 2), p.x, p.y, SPROUT_LOW)
	for i in roundi(PI * max_r * max_r * front_density):
		var p := _random_point(max_r - 0.1)
		# chừa chỗ nhân vật quỳ; gai nhỏ mọc đủ xa để ngọn thấp hơn chân
		if not is_front(p.x, p.y, 0.2) or absf(p.x) < 0.75 and p.y < 1.3:
			continue
		if p.y > 2.4 and randf() > 0.6:
			_add_thorn(Layer.SMALL, _pick(3, 0.3, i % 2), p.x, p.y, SPROUT_LOW)
		else:
			_add_thorn(Layer.SMALL, TINY + _pick(4, 0.22, i % 2), p.x, p.y, 1.0)
	for i in roundi(PI * max_r * max_r * grass_density):
		var p := _random_point(max_r)
		if absf(p.x) < 0.45 and p.y > 0.0 and p.y < 0.65:
			continue
		_add_thorn(Layer.SMALL, GRASS + i % 8, p.x, p.y, 1.0)
	_sort_pending()

## Vành thân lớn ngả ngược chiều nhau (bắt chéo), vành trong thân vừa, mép phía trước gai nhỏ.
func _plant_rim() -> void:
	var n := roundi(TAU * _r / outer_spacing)
	for i in n:
		var a := float(i) / n * TAU + (randf() - 0.5) * 0.1
		var p: Vector2 = Vector2.from_angle(a) * (_r + [0.3, -0.2, 0.05][i % 3] + (randf() - 0.5) * 0.2)
		if is_front(p.x, p.y, 0.4):
			continue
		if p.y > 0.5:
			_add_rim(Layer.MID, _pick(3, 0.42, i % 2), p, SPROUT_MID)
		else:
			_add_rim(Layer.BIG, _pick(5, 0.5, i % 2), p, SPROUT_BIG)
	n = roundi(TAU * (_r - 0.6) / inner_spacing)
	for i in n:
		var a := (i + 0.5) / n * TAU + (randf() - 0.5) * 0.2
		var p := Vector2.from_angle(a) * (_r - 0.7 + (randf() - 0.5) * 0.5)
		if is_front(p.x, p.y, 0.4):
			continue
		if p.y > 0.2:
			_add_rim(Layer.SMALL, _pick(3, 0.3, (i + 1) % 2), p, SPROUT_LOW)
		else:
			_add_rim(Layer.MID, _pick(3, 0.42, (i + 1) % 2), p, SPROUT_MID)
	n = roundi(TAU * _r / front_rim_spacing)
	for i in n:
		var p := Vector2.from_angle(float(i) / n * TAU) * _r
		if not is_front(p.x, p.y, 0.4):
			continue
		if p.y > 2.0 and i % 3 != 0:
			_add_rim(Layer.SMALL, _pick(3, 0.3, i % 2), p, SPROUT_LOW)
		else:
			_add_rim(Layer.SMALL, TINY + _pick(4, 0.22, i % 2), p, 1.0)
	_sort_pending()

func _add_rim(layer: Layer, cell: int, p: Vector2, sprout: float) -> void:
	var it := _add_thorn(layer, cell, p.x, p.y, sprout)
	if it.is_empty():
		return
	it.d = minf(it.d, _r)                       # thân nhô ra ngoài mép vẫn nhú khi tầm lan tới mép
	_rim.append(it)

func _random_point(r: float) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * sqrt(randf()) * r

# =================== Đòn, xiên ===================

## Đánh mọi quái trong rừng. Trả về các mục tiêu trúng đòn.
func _blast(power: float, statuses: Array[StatusData]) -> Array[HurtArea3D]:
	var b := AreaBlast.new()
	b.source = caster
	b.skill_id = data.id
	b.element = data.element
	b.power = power
	b.radius = _r + 0.2
	b.secondary_ratio = 1.0                      # tối thượng: mọi quái trong vùng nhận đủ
	b.mask = caster.target_hurt_mask
	b.statuses = statuses
	b.can_trigger_reaction = true
	var center := global_position + Vector3.UP * 1.0
	var targets := b.find_targets(caster, center)
	b.detonate(caster, center)
	return targets

func _strike(charge: int) -> Array[HurtArea3D]:
	var targets := _blast(_d.get_charge_power(level, charge), _d.get_burst_statuses(level))
	for hurt in targets:
		if not is_instance_valid(hurt):
			continue
		_spawn_once(&"hit", hurt.global_position, Vector2.ZERO)
		var enemy := hurt.owner as EnemyCharacter
		if enemy == null:
			continue
		var at := _local(enemy.global_position)
		var st := enemy.status
		var boss := st != null and (st.is_boss or st.is_miniboss)
		var front := is_front(at.x, at.y)
		if not front and not boss:
			_pierce(at)
		_link_drain(enemy)
		if boss or st == null or (enemy.health and enemy.health.is_dead) or not st.is_stunned():
			continue                                # boss chỉ choáng; kháng choáng thì không bị giữ
		_held.append({e = enemy, base = enemy.global_position, gravity = enemy.gravity_enabled,
			lift = 0.0 if front or enemy.is_flying() else 1.0})
		enemy.gravity_enabled = false
	return targets

## Ba thân gai đâm chéo qua một con quái. delay: giây tính từ lúc rừng bùng.
func _pierce(at: Vector2, delay := 0.03) -> void:
	var k := (randi() % 2) * 2
	for a: Array in [[Layer.BIG, PIERCE + k, -0.95, 0.06], [Layer.BIG, PIERCE + 2 - k + 1, 0.9, -0.06],
			[Layer.MID, _pick(3, 0.0, 1), -0.2, -0.1]]:
		var off: Vector2 = OFFSETS[a[0]][a[1]]
		_add(a[0], a[1], at.x + a[2], at.y + a[3], 0.0, off, delay)

func _hold_enemies() -> void:
	var t := _now - _impact
	var up := 1.0 - pow(1.0 - clampf(t / 0.14, 0.0, 1.0), 2.0)
	var v := clampf(t / 0.42, 0.0, 1.0)
	var h := lift_height * up + lift_toss * sin(v * PI) * (1.0 - v * 0.4)
	for i in range(_held.size() - 1, -1, -1):
		var q := _held[i]
		var e: Variant = q.e
		if not is_instance_valid(e) or (e.health and e.health.is_dead) or not e.is_inside_tree() \
				or not e.status or not e.status.is_stunned():
			_release(q)
			_held.remove_at(i)
			continue
		e.velocity = Vector3.ZERO
		e.global_position = q.base + Vector3.UP * h * q.lift + _tug_from(q.base)

func _release(q: Dictionary) -> void:
	var e: Variant = q.e
	if not is_instance_valid(e) or (e.health and e.health.is_dead):
		return                                       # state Dead tự tắt trọng lực
	e.gravity_enabled = q.gravity

func _release_all() -> void:
	for q in _held:
		_release(q)
	_held.clear()
	_cut_all_drains()

# =================== Dây hút sinh lực ===================

func _link_drain(e: EnemyCharacter) -> void:
	var st := e.status
	if _d.drain_status == null or st == null or (e.health and e.health.is_dead) or not st.is_stunned():
		return
	if st.has_status(_d.drain_status.id) or st.resists(_d.drain_status.id):
		return
	st.apply(_d.make_drain_status(level, st.get_stacks_with_tag(&"poison")), caster)
	# min_health đang > 0: nhiệm vụ / cutscene đang tự quản, không đụng vào.
	var kept := _d.drain_keeps_alive and e.health != null and e.health.min_health <= 0.0 \
		and not (st.is_boss or st.is_miniboss)
	if kept:
		e.health.min_health = 1.0
	var line := StagTether.make(self, 0, pixel_size)
	_drains.append({e = e, line = line, kept = kept, wave = line.wave_px, px = line.px_scale})

func _update_drains() -> void:
	if _drains.is_empty():
		return
	if not is_instance_valid(caster) or (caster.health and caster.health.is_dead) \
			or _flat_distance(caster.global_position) > _r + _d.drain_leash:
		_cut_all_drains()
		return
	var k := _taut()
	for i in range(_drains.size() - 1, -1, -1):
		var q := _drains[i]
		var e: Variant = q.e
		if not is_instance_valid(e) or not e.is_inside_tree() or (e.health and e.health.is_dead) \
				or not e.status.is_stunned():
			_cut_drain(q)
			_drains.remove_at(i)
			continue
		var line: StagTether = q.line
		line.set_points(caster.global_position + Vector3.UP, e.global_position + Vector3.UP)
		line.active = k > 0.0 or e.health == null or e.health.current > 1.0     # cạn máu: dây mảnh đi
		line.wave_px = q.wave * (1.0 - k)
		line.px_scale = q.px * (1.0 + k)
		if k > 0.6:
			line.set_colors(TAUT_COLORS)

func _cut_drain(q: Dictionary) -> void:
	var e: Variant = q.e
	if is_instance_valid(e):
		if e.status:
			e.status.remove(_d.drain_status.id)
		if q.kept and e.health:
			e.health.min_health = 0.0
	if is_instance_valid(q.line):
		q.line.queue_free()

func _cut_all_drains() -> void:
	for q in _drains:
		_cut_drain(q)
	_drains.clear()

## Dây căng tới đâu (0 → 1) trong nhịp lấy đà của cú siết.
func _taut() -> float:
	if _crushed or _crush_from >= NEVER:
		return 0.0
	return clampf((_now - _crush_from) / maxf((_crush_at - _crush_from) * 0.65, 0.01), 0.0, 1.0)

func _tug_from(base: Vector3) -> Vector3:
	var k := _taut()
	if k <= 0.0 or _drains.is_empty() or not is_instance_valid(caster):
		return Vector3.ZERO
	var v := caster.global_position - base
	v.y = 0.0
	return v.normalized() * TUG * k * k

func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

# =================== Siết gai ===================

## Bốn vòng gai đâm lên lần lượt từ vành vào tâm trong nhịp lấy đà. Chỉ là hình.
func _grow_crush_rings(windup: float) -> void:
	var stand := _local(caster.global_position) if is_instance_valid(caster) else Vector2.ZERO
	for k in 4:
		var r := _r * (0.86 - 0.17 * k)
		var n := roundi(r * 5.2)
		for i in n:
			var p := Vector2.from_angle((i + k * 0.5) / n * TAU) * r
			if p.length() < clear_radius or p.distance_to(stand) < 0.8:
				continue
			var layer := Layer.SMALL if is_front(p.x, p.y) or p.y > 0.6 else Layer.MID
			var cell := _pick(3, 0.15, i % 2)
			_add(layer, cell, p.x, p.y, 0.0, OFFSETS[layer][cell], _now - _impact + windup * (k + 1) / 5.0)

func _crush_strike() -> void:
	_crushed = true
	_cut_all_drains()                            # trả min_health trước, để cú siết giết được
	for hurt in _blast(_d.get_crush_power(level, _charge), []):
		if not is_instance_valid(hurt):
			continue
		_spawn_once(&"hit", hurt.global_position, Vector2.ZERO, 1.4)
		var at := _local(hurt.global_position)
		if not is_front(at.x, at.y):
			for x: float in [-0.35, 0.35]:
				_pierce(at + Vector2(x, -0.05), _now - _impact)
	_throw_dirt()
	_shed_leaves()
	_end_at = _now + wither_time
	_set_all(&"wilt_at", maxf(_now, _impact + tree_delay + 0.6))     # siết sớm: chờ tán xòe xong mới héo
	crushed.emit()

## Gai đứng ngay trước quái (phía camera) chỉ đâm nửa chừng để thấy quái bị xiên.
func _clear_in_front_of(targets: Array[HurtArea3D]) -> void:
	for hurt in targets:
		if not is_instance_valid(hurt) or not (hurt.owner is Node3D):
			continue
		var c := _local((hurt.owner as Node3D).global_position)
		for it in _items:
			if it.layer > Layer.MID or it.ek <= 0.0 or it.top <= 0.0:
				continue
			if absf(it.x - c.x) < 0.95 and it.z > c.y - 0.2 and it.z < c.y + 2.4:
				it.top = 0.45
				_write(it)

# =================== Hóa cây ===================

## Chọn thân lớn trên vành (không liền nhau, tán không đè lên quái) để xòe tán.
func _grow_trees(targets: Array[HurtArea3D]) -> void:
	_tall.clear()
	var last := -2
	var k := 0
	for it in _rim:
		if it.layer != Layer.BIG:
			continue
		k += 1
		_tall.append(it)
		it.tip = TIP[it.cell % 10] * pixel_size
		if it.top < 1.0 or k - last <= 1:
			continue
		var clear := true
		for hurt in targets:
			if is_instance_valid(hurt) and hurt.owner is Node3D \
					and _covers(it, (hurt.owner as Node3D).global_position + Vector3.UP * 1.5, 1.6):
				clear = false
				break
		if not clear:
			continue
		last = k
		var c: int = it.cell % 10
		var kind := randi() % 3 * CANOPY_STAGES * 2
		var g := randf() * 0.3
		var br: Vector2 = BRANCH[c] + Vector2(-17.0 if BRANCH[c].x > 0.0 else 17.0, 6.0)
		_add_canopy(it, kind + CANOPY_STAGES, br, g)
		_add_canopy(it, kind, TIP[c], g)

func _add_canopy(trunk: Dictionary, cell: int, at_px: Vector2, delay: float) -> void:
	# nhích về phía camera để tán vẽ trước thân
	var it := _add(Layer.CANOPY, cell, trunk.x, trunk.z + 0.02, 0.0, at_px, delay)
	if it.is_empty():
		return
	it.tip = at_px * pixel_size
	_tall.append(it)

## Thân / tán đứng trước người chơi hay quái mà che mất thì vẽ thưa (xen kẽ điểm ảnh).
func _thin_covering() -> void:
	var seen_through: Array[Vector3] = []
	if is_instance_valid(caster):
		seen_through.append(caster.global_position + Vector3.UP)
	var mobs: Array[Vector3] = []
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var e := n as EnemyCharacter
		if e and not (e.health and e.health.is_dead) and e.global_position.distance_to(global_position) < _r + 5.0:
			mobs.append(e.global_position + Vector3.UP)
	for it in _tall:
		var hide := false
		for p in seen_through:
			hide = hide or _covers(it, p, 0.7)
		if it.layer == Layer.CANOPY and not hide:
			for p in mobs:
				if _covers(it, p, 0.5):
					hide = true
					break
		var a := 0.0 if hide else 1.0
		if it.seen != a:
			it.seen = a
			_write(it)

## Trên màn hình, hình của it có che điểm p (đứng sau nó) không. pad: bề rộng thêm (m).
func _covers(it: Dictionary, p: Vector3, pad: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var v: Vector3 = p - (global_position + it.p)
	if v.dot(_toward) > 0.0:
		return false                                 # p ở phía trước
	var s := Vector2(v.dot(cam.global_basis.x), v.dot(cam.global_basis.y))
	var tip: Vector2 = it.tip
	if it.layer == Layer.CANOPY:
		return s.distance_to(tip) < 1.2 + pad
	return s.distance_to(Geometry2D.get_closest_point_to_segment(s, Vector2.ZERO, tip)) < pad

# =================== Tường gai ===================

## Quái ngoài không vào được, quái trong (boss) không ra được. Quái mới tới xét lần đầu thấy.
func _hold_wall() -> void:
	var c := global_position
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var e := n as EnemyCharacter
		if e == null or (e.health and e.health.is_dead) or _is_held(e):
			continue
		var d := Vector2(e.global_position.x - c.x, e.global_position.z - c.z)
		var dist := d.length()
		if dist > _r + 3.0:
			continue
		var key := e.get_instance_id()
		if not _sides.has(key):
			_sides[key] = dist < _r
		var inside: bool = _sides[key]
		var lim := _r - wall_pad if inside else _r + wall_pad
		if (inside and dist > lim) or (not inside and dist < lim):
			var u := d / maxf(dist, 0.001)
			e.global_position.x = c.x + u.x * lim
			e.global_position.z = c.z + u.y * lim
			var v := Vector2(e.velocity.x, e.velocity.z)
			var radial := v.dot(u)
			if (inside and radial > 0.0) or (not inside and radial < 0.0):
				v -= u * radial
				e.velocity.x = v.x
				e.velocity.z = v.y

func _is_held(e: EnemyCharacter) -> bool:
	for q in _held:
		if is_same(q.e, e):
			return true
	return false

func _block_projectiles() -> void:
	for n in get_tree().get_nodes_in_group(Projectile3D.GROUP):
		var p := n as Projectile3D
		if p == null or not is_instance_valid(p):
			continue
		var src := p.get_source()
		if src == null or src == caster or not src.is_in_group(Constants.Groups.ENEMY):
			continue
		var h := p.global_position.y - global_position.y
		var dist := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if h < -0.5 or h > wall_height or dist < _r - 0.7 or dist > _r + 0.4:
			continue
		_spawn_once(&"hit", p.global_position, Vector2.ZERO, 0.6)
		p.block()

# =================== Hình phụ ===================

## Đất văng ở gốc các thân lớn, bụi quanh mép.
func _throw_dirt() -> void:
	var i := 0
	for it in _rim:
		if it.layer != Layer.BIG:
			continue
		i += 1
		var pos: Vector3 = global_position + it.p
		if i % 4 == 0 and clod_texture:
			Vfx.burst(self, clod_texture, pos + Vector3.UP * 0.1, 7, 6.5, 0.6, 0.2, -14.0)
		elif i % 4 == 2:
			_spawn_once(&"dust", pos + _toward * 0.1, Vector2(0, 10), 1.4)

## Lá rụng từ các tán lúc héo.
func _shed_leaves() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or fx_frames == null or not fx_frames.has_animation(&"leaf"):
		return
	for it in _tall:
		if it.layer != Layer.CANOPY or it.seen < 1.0:
			continue
		for i in 3:
			var tip: Vector2 = it.tip + Vector2(randf_range(-0.9, 0.9), randf_range(-0.4, 0.3))
			var from: Vector3 = global_position + it.p + cam.global_basis.x * tip.x + cam.global_basis.y * tip.y
			var s := Vfx.make_sprite(fx_frames, &"leaf", pixel_size)
			s.modulate = Color(0.95, 0.72, 0.42)      # lá xanh nhuộm sang màu khô
			s.visible = false
			add_child(s)
			s.global_position = from
			s.play(&"leaf")
			var tw := s.create_tween()
			tw.tween_interval(0.15 + i * 0.25 + randf() * 0.2)
			tw.tween_callback(s.show)
			tw.tween_property(s, ^"global_position",
				from + _side * randf_range(-0.5, 0.5) + Vector3.DOWN * randf_range(1.6, 2.4), 0.9) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(s.queue_free)

func _spawn_once(anim: StringName, pos: Vector3, off: Vector2, sc := 1.0) -> void:
	if fx_frames == null or not fx_frames.has_animation(anim) or not is_inside_tree():
		return
	var parent: Node = get_parent() if get_parent() else self
	Vfx.spawn_once(parent, fx_frames, anim, pos, 0.025 * sc, off)

## Không có dữ liệu skill: chỉ hiện một vài gai, tán và mảng cỏ để shader được dịch sẵn.
func _show_for_prewarm() -> void:
	_set_all(&"impact", 0.0)
	_set_all(&"now", tree_delay + 1.0)
	_set_ground(&"reach", 3.0)
	for l in mini(_meshes.size(), 4):
		_meshes[l].set_instance_transform(0, Transform3D.IDENTITY)
		_meshes[l].set_instance_custom_data(0, Color(0, 0, 0, 0))
		_meshes[l].set_instance_color(0, Color(0, 1, 1, 1))
		_meshes[l].visible_instance_count = 1

# =================== Tiện ích ===================

## Vị trí thế giới → (phải màn hình, về phía camera) so với tâm vùng.
func _local(p: Vector3) -> Vector2:
	var v := p - global_position
	return Vector2(v.dot(_side), v.dot(_toward))

## Cao độ đất (so với tâm) dưới điểm p, dò một tia cho mỗi ô 0,8 m. null: vực, đỉnh vách cao hơn chân.
func _height_at(p: Vector3) -> Variant:
	var key := Vector2i(roundi(p.x / 0.8), roundi(p.z / 0.8))
	if not _heights.has(key):
		var c := global_position + Vector3(key.x * 0.8, 0.0, key.y * 0.8)
		var hit: Variant = Ground.ray(self, c + Vector3.UP * 2.5, c + Vector3.DOWN * 6.0)
		_heights[key] = null if hit == null or hit.y > global_position.y + 0.8 else hit.y - global_position.y
	return _heights[key]
