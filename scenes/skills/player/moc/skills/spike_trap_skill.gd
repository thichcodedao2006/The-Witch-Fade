# res://scenes/skills/player/moc/skills/spike_trap_skill.gd
class_name SpikeTrapSkill
extends TrapSkill

## MOC-04 Bãi Gai.
## - Bấm (giữ nhắm, thả): búng hạt (anim seed_flick, hạt rời tay ở throw_delay), hạt cắm đất → bãi gai.
## - Combo ném: sau mỗi lần ném có throw_window giây để dùng tiếp như một chiêu bình thường
##   (giữ nhắm, thả ném), tối đa max_count hạt một chuỗi (Lv1 2, Lv2 3). Trong combo skill KHÔNG hồi
##   chiêu, hạt ném tiếp không tốn mana, ô skill có vòng xanh chạy theo thời gian combo còn
##   (get_combo_ratio). Đang giữ nhắm thì thời gian combo dừng lại. Hết hạt hoặc hết giờ: hồi chiêu
##   bắt đầu tính từ lúc đó.
## - Bùng gai: nhấn lại lúc đang hồi chiêu mà còn bãi → mọi bãi bùng (dừng hình, đâm mạnh, hất văng)
##   rồi biến mất.
## - Vững: người chơi đứng trong một bãi đã mọc → giảm sát thương nhận (steady_reduction),
##   trúng đòn không khựng, không bị đẩy (PlayerCharacter.is_steady()), vòng lá đứng yên dưới chân.
## - Hồi máu: cũng khi đứng trong bãi, mỗi heal_interval giây hồi heal_ratio máu tối đa.
##   Tính một lần cho người chơi theo bãi cấp cao nhất đang đứng, nên nhiều bãi không cộng dồn.
## Số liệu trong SpikeTrapSkillData (resources/skills/moc/spike_trap_skill.tres).

const STEADY_SRC := &"moc04:steady"

@export_group("Vững")
## Vòng lá dưới chân (MOC-04_steady.png).
@export var steady_texture: Texture2D
## Ảnh vòng 64 px, bán kính vẽ 22 px: 0.034 → vòng rộng khoảng 0,75 m.
@export var steady_pixel_size := 0.034
@export var steady_height := 0.03
## Thời gian hiện / tắt vòng (giây).
@export var steady_fade := 0.15

var _chain_active := false
var _chain_level := 1
var _chain_left := 0                 # số hạt còn ném được trong chuỗi
var _window_until := 0.0             # giây thật
var _aiming := false                 # đang giữ nhắm (đồng hồ combo dừng)
var _paused_left := 0.0
var _steady_level := 0               # 0 = không Vững; > 0 = cấp của bãi đang đứng
var _heal_left := 0.0                # giây tới lần hồi máu kế tiếp
var _ring: Sprite3D
var _ring_tween: Tween
var _was_cooling := false            # hồi chiêu frame trước (để bắt lúc hồi chiêu vừa xong)

# =================== Thi triển ===================

## Vừa đi vừa ném: không vào state Cast, seed_flick chạy phủ lên lúc đi.
func roots_caster() -> bool:
	return false

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	if _chain_active:
		# Hạt ném tiếp trong combo
		_chain_left -= 1
	else:
		# Lần đầu: mở combo
		var d := data as SpikeTrapSkillData
		_chain_level = level
		_chain_left = (d.get_max_count(level) if d else 2) - 1
		_chain_active = true
	_window_until = _now() + _window()
	place_trap(_chain_level, dir, target)
	if _chain_left <= 0:
		_end_chain()

## Hồi chiêu do skill tự đặt khi combo kết thúc (_end_chain), không phải ngay sau mỗi lần ném.
func starts_cooldown_on_cast() -> bool:
	return false

## Hạt ném tiếp trong combo không tốn mana.
func get_mana_cost(level: int) -> float:
	return 0.0 if _chain_active else super.get_mana_cost(level)

## Vòng xanh trên ô skill: phần thời gian combo còn lại (1 → 0).
func get_combo_ratio() -> float:
	if not _chain_active:
		return 0.0
	return clampf((_window_until - _now()) / maxf(_window(), 0.01), 0.0, 1.0)

## Nhấn lại lúc đang hồi chiêu mà còn bãi: mọi bãi bùng gai. Trong combo: để SkillCaster nhắm như thường.
func on_recast_pressed() -> bool:
	if _chain_active or _cooldown_left() <= 0.0:
		return false
	var traps := _live_traps()
	if traps.is_empty():
		return false
	for t in traps:
		t.burst()
	return true

## Đang giữ nhắm hạt tiếp theo: dừng đồng hồ combo (không bị hết giờ giữa lúc nhắm).
func charge_begin() -> void:
	_aiming = true
	_paused_left = _window_until - _now()

func charge_end(_casted: bool) -> void:
	_aiming = false

func _end_chain() -> void:
	if not _chain_active:
		return
	_chain_active = false
	_chain_left = 0
	var sc := _caster_sc()
	if sc and data:
		sc.start_cooldown(data.id, data.get_cooldown(_chain_level))

# =================== Vững ===================

func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster):
		return
	if _chain_active:
		if _aiming:
			_window_until = _now() + _paused_left
		elif _now() > _window_until:
			_end_chain()
	# Hồi chiêu vừa xong: bãi của lượt trước tự héo (bấm tiếp là lượt mới, không lẫn với bùng gai)
	var cooling := _cooldown_left() > 0.0
	if _was_cooling and not cooling:
		for t in _live_traps():
			t.expire()
	_was_cooling = cooling
	var lv := 0
	for t in _live_traps():
		var inside := t.is_grown() and t.contains(caster.global_position)
		t.set_occupied(inside)
		if inside:
			lv = maxi(lv, t.level)
	_set_steady(lv)
	_heal(delta)
	if _ring and _ring.visible:
		var feet := caster.global_position + _visual_feet_offset()
		_ring.global_position = feet + Vector3.UP * steady_height

func _heal(delta: float) -> void:
	var d := data as SpikeTrapSkillData
	if _steady_level <= 0 or d == null or caster.health == null:
		return
	_heal_left -= delta
	if _heal_left <= 0.0:
		_heal_left += d.heal_interval
		caster.health.heal(caster.health.max_health * d.get_heal_ratio(_steady_level) * d.heal_interval)

func _set_steady(lv: int) -> void:
	if lv == _steady_level:
		return
	if _steady_level == 0:                   # vừa bước vào: nhịp đầu tới sau heal_interval
		_heal_left = (data as SpikeTrapSkillData).heal_interval if data is SpikeTrapSkillData else 1.0
	_steady_level = lv
	var player := caster as PlayerCharacter
	if caster.stats:
		caster.stats.remove_by_source(STEADY_SRC)
	if lv > 0:
		var d := data as SpikeTrapSkillData
		var red: float = d.get_steady_reduction(lv) if d else 0.2
		if caster.stats:
			caster.stats.add_modifier(Constants.Stat.DAMAGE_TAKEN, Constants.ModifierOp.PERCENT_ADD,
				-red, STEADY_SRC)
	if player:
		player.set_steady(STEADY_SRC, lv > 0)
	_show_ring(lv > 0)

func _show_ring(on: bool) -> void:
	if steady_texture == null:
		return
	if _ring == null:
		_ring = Sprite3D.new()
		_ring.texture = steady_texture
		_ring.pixel_size = steady_pixel_size
		_ring.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_ring.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_ring.axis = Vector3.AXIS_Y
		_ring.shaded = false
		_ring.modulate.a = 0.0
		_ring.visible = false
		world().add_child(_ring)
	if _ring_tween and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring_tween = create_tween()
	if on:
		_ring.visible = true
		_ring.global_position = caster.global_position + _visual_feet_offset() + Vector3.UP * steady_height
		_ring_tween.tween_property(_ring, "modulate:a", 1.0, steady_fade)
	else:
		_ring_tween.tween_property(_ring, "modulate:a", 0.0, steady_fade)
		_ring_tween.tween_callback(_ring.hide)

func _exit_tree() -> void:
	# Bị gỡ khỏi ô skill: trả lại Vững ngay, không tween
	if is_instance_valid(caster) and _steady_level > 0:
		if caster.stats:
			caster.stats.remove_by_source(STEADY_SRC)
		var player := caster as PlayerCharacter
		if player:
			player.set_steady(STEADY_SRC, false)
	_steady_level = 0
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null

# =================== Helper ===================

func _live_traps() -> Array[SpikeTrap]:
	var out: Array[SpikeTrap] = []
	for t in get_traps():
		var s := t as SpikeTrap
		if s and s.is_active():
			out.append(s)
	return out

func _caster_sc() -> SkillCaster:
	return get_parent() as SkillCaster

func _cooldown_left() -> float:
	var sc := _caster_sc()
	return sc.get_cooldown_left(data) if sc and data else 0.0

func _window() -> float:
	var d := data as SpikeTrapSkillData
	return d.throw_window if d else 2.0

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
