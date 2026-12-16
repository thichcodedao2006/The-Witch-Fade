# res://scenes/skills/player/moc/instances/vine_whip.gd
class_name VineWhip
extends SkillEntity

## MOC-01 Roi Dây Leo — một sợi roi bện từ tay người chơi.
## Khớp anim whip (9 khung · 14 fps, tay duỗi thẳng ở khung 4 = 0,286 s):
##   chờ sprout_delay → sprout: dây trồi từ tay, quấn thành nút gốc
##   → lash: dây vươn HẾT CỠ, xuyên địch; ai bị đầu roi chạm: sát thương + Choáng dây
##   → hold: căng ở cuối tầm
##   → retract: rút dây, mọi địch đã trúng bị kéo về cùng lúc (quái miễn khựng: boss, mini-boss thì không)
##   → thả: gỡ Choáng dây, áp release_status (Quấn quanh), mở khóa người dùng
##   → wither: nút gốc tàn rồi tự xóa.

@export_group("Trạng thái")
## Choáng dây: blocks_actions, boss_rule IMMUNE. duration chỉ là giới hạn an toàn, code tự gỡ khi thả.
@export var bind_status: StatusData
## Áp lên mọi mục tiêu đã trúng lúc thả (Quấn quanh). Để trống: không áp.
@export var release_status: StatusData
## Hiệu ứng khi đầu roi trúng mục tiêu (tùy chọn).
@export var hit_effect: PackedScene
@export var hit_effect_height := 0.8

@export_group("Khớp animation")
## Chờ sau khi bấm rồi nút gốc mới trồi (khung 2 của anim whip).
@export var sprout_delay := 0.086
## Phần thời gian anim lash mà vùng va chạm đã dài hết tầm (khung 5/6 của sheet).
@export_range(0.1, 1.0) var reach_full_at := 0.83
## Thời gian căng ở cuối tầm trước khi rút.
@export var hold_time := 0.2
## Khoảng pixel trên sheet từ gốc dây tới đầu roi lúc vươn hết.
@export var vine_px := 192.0
## Toạ độ pixel của gốc dây (tay) trong một ô sheet.
@export var root_px := Vector2(34, 32)
## Chiều cao vùng va chạm (mét), đủ bao thân quái và quái bay thấp.
@export var hit_height := 1.6
## Đẩy hình về phía camera (mét) để gốc dây không bị thân người dùng che.
@export var toward_camera := 0.2
## Khóa di chuyển người dùng từ lúc bấm tới lúc dây rút xong.
@export var lock_caster := true

@export_group("Tên animation")
@export var anim_sprout: StringName = &"sprout"
@export var anim_lash: StringName = &"lash"
@export var anim_hold: StringName = &"hold"
@export var anim_retract: StringName = &"retract"
@export var anim_wither: StringName = &"wither"

@export_group("Cảm giác trúng đòn")
## Dừng hình khi trúng (giây thật). 0 = không dừng.
@export var hitstop_time := 0.06
@export var shake_strength := 0.06
@export var shake_time := 0.08

@onready var _pivot: Node3D = $Pivot
@onready var _area: HitArea3D = $Pivot/HitArea3D
@onready var _shape: CollisionShape3D = $Pivot/HitArea3D/CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _vine: AnimatedSprite3D = $Visual/Vine

## LineSkill gán: sợi chính khóa / mở khóa người dùng; sổ trúng dùng chung của lần thi triển.
var is_main := true
var hit_registry: Dictionary = {}

var _length := 6.0
var _width := 1.2
var _box: BoxShape3D
var _targets: Array[Node3D] = []      # mục tiêu đã trúng, theo thứ tự
var _pulls: Array[Dictionary] = []    # {body, dir, left, speed}
var _released := false

func _ready() -> void:
	if is_main and lock_caster:
		caster.lock_movement(3.0)             # giới hạn an toàn; mở khóa lúc thả hoặc _exit_tree()
	if is_main:
		AudioManager.play_at(&"player_vine_whip", caster.global_position)   # tiếng nhân vật tung roi

	var size := area_size()
	_length = size.x
	_width = size.y

	# Va chạm nằm trên mặt đất; hình nằm dọc mặt đất, lật về camera
	Orient.face_ground(_pivot, aim_dir)
	Orient.face_along_ground(_visual, global_position, aim_dir, toward_camera)
	_vine.pixel_size = _length / vine_px
	_fit_root()

	_box = BoxShape3D.new()
	_shape.shape = _box
	_set_reach(0.0)

	var statuses: Array[StatusData] = []
	if bind_status:
		statuses.append(bind_status)
	setup_hit_area(_area, data.get_power(level), statuses)

	# 1. Chờ tay vung tới rồi nút gốc trồi ra
	_vine.visible = false
	await wait(sprout_delay)
	if not still_valid():
		return
	_vine.visible = true
	await _play_and_wait(anim_sprout)
	if not still_valid():
		return

	# 2. Vươn hết cỡ, xuyên địch
	_vine.play(anim_lash)
	await _extend(SkillEntity.anim_length(_vine, anim_lash))
	if not still_valid():
		return
	if _vine.is_playing() and _vine.animation == anim_lash:
		await _vine.animation_finished
	if not still_valid():
		return

	# 3. Căng ở cuối tầm
	_vine.play(anim_hold)
	await wait(hold_time)
	if not still_valid():
		return

	# 4. Rút dây, kéo mục tiêu về cùng lúc
	var retract_time := maxf(SkillEntity.anim_length(_vine, anim_retract), 0.1)
	_start_pull(retract_time)
	await _play_and_wait(anim_retract)
	if not still_valid():
		return

	# 5. Thả: gỡ Choáng, áp Quấn quanh, mở khóa người dùng; nút gốc tàn
	_release()
	await _play_and_wait(anim_wither)
	queue_free()

func _exit_tree() -> void:
	_release()                               # bị gỡ giữa chừng: không để quái kẹt Choáng

func _physics_process(delta: float) -> void:
	for p in _pulls:
		var body: CharacterBody3D = p.body
		if p.left <= 0.0 or not is_instance_valid(body):
			continue
		var step: float = minf(p.speed * delta, p.left)
		var col := body.move_and_collide(p.dir * step)
		p.left = 0.0 if col else p.left - step   # gặp tường thì dừng kéo

# =================== Vươn dây ===================

## Kéo dài vùng va chạm theo anim lash, gây đòn mục tiêu mới lọt vào mỗi frame vật lý.
func _extend(duration: float) -> void:
	var full := maxf(duration * reach_full_at, 0.05)
	var t := 0.0
	while t < full:
		t += get_physics_process_delta_time()
		_set_reach(minf(t / full, 1.0) * _length)
		await get_tree().physics_frame          # chờ engine cập nhật vùng chồng lên
		if not still_valid():
			return
		_hit_new_targets()
	_set_reach(_length)
	await get_tree().physics_frame
	if still_valid():
		_hit_new_targets()

## Vùng va chạm từ gốc dây, dài reach mét về phía +X của Pivot.
func _set_reach(reach: float) -> void:
	reach = maxf(reach, 0.05)
	_box.size = Vector3(reach, hit_height, _width)
	_shape.position = Vector3(reach * 0.5, 0.0, 0.0)

func _hit_new_targets() -> void:
	var hit_any := false
	for a in _area.get_overlapping_areas():
		if hit_registry.has(a):
			continue                               # lần thi triển này đã xét vùng này rồi
		hit_registry[a] = true
		if not _area.hit(a):
			continue
		hit_any = true
		AudioManager.play_at(&"MOC-01_hit", a.global_position)   # roi quất trúng quái
		var target := a.owner as Node3D
		if target and not _targets.has(target):
			_targets.append(target)
		if hit_effect:
			var fx: Node3D = hit_effect.instantiate()
			Vfx.draw_on_top(fx)
			get_parent().add_child(fx)
			fx.global_position = a.global_position + Vector3.UP * hit_effect_height
	if hit_any:
		shake_camera(shake_strength, shake_time)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)

# =================== Kéo / thả ===================

## Tính quãng kéo cho từng mục tiêu: về phía người dùng pull_distance mét, không gần hơn pull_min_distance.
## Quái miễn khựng (boss, mini-boss) không bị kéo.
func _start_pull(duration: float) -> void:
	var line := data as LineSkillData
	var pull: float = line.get_pull_distance(level) if line else 0.0
	if pull <= 0.0:
		return
	for t in _targets:
		var body := t as CharacterBody3D
		if body == null or not is_instance_valid(body) or body == caster:
			continue
		if body.has_method(&"is_stagger_immune") and body.call(&"is_stagger_immune"):
			continue
		var to := caster.global_position - body.global_position
		to.y = 0.0
		var dist := to.length()
		var move := minf(pull, dist - line.pull_min_distance)
		if dist < 0.01 or move <= 0.01:
			continue
		_pulls.append({body = body, dir = to / dist, left = move, speed = move / duration})

func _release() -> void:
	if _released:
		return
	_released = true
	_pulls.clear()
	for t in _targets:
		if not is_instance_valid(t):
			continue
		var st := t.get(&"status") as StatusComponent
		if st == null:
			continue
		if bind_status:
			st.remove(bind_status.id)
		if release_status and is_instance_valid(caster):
			st.apply(release_status, caster)
	if is_main and lock_caster and is_instance_valid(caster):
		caster.unlock_movement()

# =================== Hình ảnh ===================

## Dời sprite cho gốc dây (root_px trên ô sheet) trùng gốc node.
func _fit_root() -> void:
	var sf := _vine.sprite_frames
	if sf == null or not sf.has_animation(anim_lash) or sf.get_frame_count(anim_lash) == 0:
		return
	var tex := sf.get_frame_texture(anim_lash, 0)
	if tex == null:
		return
	var cell := tex.get_size()
	_vine.centered = true
	_vine.offset = Vector2(cell.x * 0.5 - root_px.x, root_px.y - cell.y * 0.5)

func _play_and_wait(anim: StringName) -> void:
	if _vine.sprite_frames and _vine.sprite_frames.has_animation(anim):
		_vine.play(anim)
		await _vine.animation_finished
