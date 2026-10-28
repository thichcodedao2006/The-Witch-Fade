extends SkillInstance

## MOC-09 Rừng Gai Trỗi Dậy — Tối thượng (chỉ Lv2).
## Đường 10 × 2 m, trễ 0,5 s (vết nứt báo trước). Rễ trồi lần lượt gần → xa:
## Power 240, Trói 2 s, 3 Gai. Cái giá: người dùng đứng yên (SkillData.cast_lock).
## Hướng trái/phải dùng sprite toàn cảnh 240×172; hướng lên/xuống dùng hàng "cột đơn" lặp dọc đường.

@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-09/MOC-09_frames.tres")
@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-09/MOC-09_particles.png")
@export var root_status: StatusData = preload("res://resources/combat/status/root.tres")
@export var thorn_status: StatusData = preload("res://resources/combat/status/thorn.tres")

@export var power := 240.0
## Dài × rộng đường lấy từ SkillData.area_size (10 × 2 m).
@export var delay := 0.5
@export var root_time := 2.0
@export var thorn_stacks := 3
## Thời gian rễ trồi hết đường (khớp animation "rise" 8 frame / 16 fps).
@export var rise_time := 0.5
## Rễ đứng lại trước khi rút xuống.
@export var stand_time := 2.0
## Khoảng cách giữa các cột khi đánh theo trục dọc màn hình.
@export var pillar_spacing := 2.0

## Đường 10 m trải trên 229 px (x 6 → 235) của frame toàn cảnh.
const PATH_PX := 229.0
const WIDE_FOOT := Vector2(0, 81)       # chân frame 240×172 ở hàng 167
const CRACK_FOOT := Vector2(0, 10)      # chân frame 240×40 ở hàng 30
const PILLAR_FOOT := Vector2(0, 60)     # chân frame 80×136 ở hàng 128

var length := 10.0
var width := 2.0
var _wide: AnimatedSprite3D
var _pillars: Array[AnimatedSprite3D] = []

func _cast() -> void:
	length = area_size().x
	width = area_size().y
	var start := caster.global_position
	global_position = start
	var ps := length / PATH_PX
	var mid := start + aim_dir * length * 0.5
	var horizontal := absf(aim_dir.x) >= absf(aim_dir.z)

	# --- Báo trước ---
	var crack: AnimatedSprite3D = null
	if horizontal:
		crack = Vfx.spawn(self, frames, &"crack", mid, ps, CRACK_FOOT)
		crack.flip_h = aim_dir.x < 0.0
	else:
		for d in _pillar_distances():
			Vfx.burst(self, Vfx.particle_texture(particles, 3), start + aim_dir * d + Vector3.UP * 0.1,
				4, 1.5, 0.4, 0.2)

	var statuses: Array[StatusData] = [SkillInstance.with_duration(root_status, root_time)]
	statuses.append_array(SkillInstance.repeat_status(thorn_status, thorn_stacks))
	var box := BoxShape3D.new()
	box.size = Vector3(width, 3.0, length)
	var area := make_hit_area(box, power, statuses)
	add_child(area)
	area.global_position = mid + Vector3.UP * 1.5
	area.look_at(area.global_position + aim_dir, Vector3.UP)

	await wait(delay)
	if crack:
		crack.queue_free()

	# --- Thi triển: rễ trồi gần → xa ---
	if horizontal:
		_wide = Vfx.spawn(self, frames, &"rise", mid, ps, WIDE_FOOT)
		_wide.flip_h = aim_dir.x < 0.0
	else:
		_spawn_pillars(start, ps)
	shake_camera(0.25, rise_time + 0.3)

	await wait_physics()
	var targets := area.get_overlapping_areas()
	targets.sort_custom(func(a: Area3D, b: Area3D) -> bool: return _along(a) < _along(b))
	var elapsed := 0.0
	for t in targets:
		if not is_instance_valid(t):
			continue
		var at := clampf(_along(t) / length, 0.0, 1.0) * rise_time
		if at > elapsed:
			await wait(at - elapsed)
			elapsed = at
		if is_instance_valid(t) and area.hit(t):
			var pos := t.global_position + Vector3.UP * 0.5
			Vfx.burst(self, Vfx.particle_texture(particles, 3), pos, 10, 5.0, 0.6, 0.25)
			Vfx.burst(self, Vfx.particle_texture(particles, 1), pos + Vector3.UP, 4, 2.0, 0.6, 0.2)
	if rise_time > elapsed:
		await wait(rise_time - elapsed)

	# --- Trúng / Dư âm ---
	if _wide:
		if _wide.is_playing():
			await _wide.animation_finished
		_wide.play(&"hit")
		await _wide.animation_finished
		_wide.play(&"hold")
		await wait(stand_time)
		_wide.play(&"sink")
		await _wide.animation_finished
	else:
		await wait(stand_time)
		for p in _pillars:
			p.play_backwards(&"pillar")
		await wait(Vfx.anim_length(frames, &"pillar"))
	queue_free()

func _pillar_distances() -> Array[float]:
	var out: Array[float] = []
	var d := pillar_spacing * 0.5
	while d < length:
		out.append(d)
		d += pillar_spacing
	return out

func _spawn_pillars(start: Vector3, ps: float) -> void:
	var dists := _pillar_distances()
	for i in dists.size():
		var pos := start + aim_dir * dists[i]
		var t := dists[i] / length * rise_time
		get_tree().create_timer(t, false, true).timeout.connect(_spawn_pillar.bind(pos, ps, i))

func _spawn_pillar(pos: Vector3, ps: float, index: int) -> void:
	var p := Vfx.spawn(self, frames, &"pillar", pos, ps, PILLAR_FOOT)
	p.flip_h = index % 2 == 1
	_pillars.append(p)

## Khoảng cách dọc theo đường từ người dùng tới vùng a.
func _along(a: Area3D) -> float:
	return (a.global_position - global_position).dot(aim_dir)
