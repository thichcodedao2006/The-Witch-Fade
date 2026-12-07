# res://player/states/dead.gd   (tên node: Dead)
extends PlayerState

## Player chết:
## 1. Dừng mọi điều khiển, bất tử, chạy animation chết (không lặp → tự dừng ở frame cuối).
## 2. Giữ frame cuối thêm hold_time giây.
## 3. Báo đã chết (entity_died) → GameManager mờ đen màn hình và hồi sinh ở checkpoint.
## _exit() trả mọi thứ về như cũ để dùng lại khi hồi sinh.

signal finished

## Tên animation chết trong thư viện của Player (death_down, death_left…).
@export var anim := "death"
## Giữ frame cuối bao lâu rồi mới báo chết (giây).
@export var hold_time := 1.0

enum Phase { ANIMATING, DONE }

var _phase := Phase.ANIMATING
var _wait := 0.0
var _measured := false

func _enter() -> void:
	var p := _player()
	p.velocity.x = 0.0
	p.velocity.z = 0.0
	p.set_invulnerable(true)

	# Tắt điều khiển: nhắm skill, dash, input
	if p.skill_caster:
		p.skill_caster.cancel_aim()
		p.skill_caster.input_enabled = false
	if p.dash:
		p.dash.cancel()

	p.clear_overlay_animation()
	p.change_animation(anim)
	_phase = Phase.ANIMATING
	_measured = false
	_wait = 0.0

func _update(delta: float) -> void:
	obj.velocity.x = 0.0
	obj.velocity.z = 0.0
	if _phase == Phase.DONE:
		return
	# change_animation() chỉ có hiệu lực ở frame vật lý sau: đo độ dài khi animation đã chạy
	if not _measured:
		_measured = true
		_wait = _animation_length(_player()) + hold_time
		return
	_wait -= delta
	if _wait <= 0.0:
		_finish()

func _exit() -> void:
	# Hồi sinh: trả điều khiển, bất tử về như cũ
	var p := _player()
	if p.skill_caster:
		p.skill_caster.input_enabled = true
	p.set_invulnerable(false)

func _finish() -> void:
	_phase = Phase.DONE
	finished.emit()
	EventBus.entity_died.emit(obj, null)

## Độ dài animation đang chạy (giây). Không có AnimationPlayer thì coi như 0.
func _animation_length(p: Node) -> float:
	var ap := p.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or ap.current_animation == "":
		return 0.0
	return ap.current_animation_length / maxf(ap.speed_scale, 0.01)
