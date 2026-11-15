# res://player/states/dead.gd   (tên node: Dead)
extends PlayerState

## Player chết:
## 1. Dừng mọi điều khiển, bất tử, chạy animation chết.
## 2. Animation xong (cộng sink_delay): sprite chìm dần xuống đất.
## 3. Chìm đủ sâu: ẩn sprite, báo đã chết (GameManager lo hồi sinh / màn thua).
## _exit() trả mọi thứ về như cũ để dùng lại khi hồi sinh.

signal finished

## Chờ thêm sau khi animation chết chạy xong rồi mới chìm (giây).
@export var sink_delay := 0.3
## Chìm sâu bao nhiêu (mét) thì ẩn đi.
@export var sink_depth := 0.6
## Tốc độ chìm (mét / giây).
@export var sink_speed := 0.8

enum Phase { ANIMATING, SINKING, DONE }

var _phase := Phase.ANIMATING
var _wait := 0.0
var _sprite: Node3D
var _sprite_y := 0.0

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

	p.change_animation(Constants.Anim.DEAD)

	_sprite = p.get_node_or_null("Sprite3D") as Node3D
	_sprite_y = _sprite.position.y if _sprite else 0.0
	_phase = Phase.ANIMATING
	_wait = _animation_length(p) + sink_delay

func _update(delta: float) -> void:
	obj.velocity.x = 0.0
	obj.velocity.z = 0.0

	match _phase:
		Phase.ANIMATING:
			_wait -= delta
			if _wait <= 0.0:
				_phase = Phase.SINKING

		Phase.SINKING:
			if _sprite == null:
				_finish()
				return
			_sprite.position.y -= sink_speed * delta
			if _sprite_y - _sprite.position.y >= sink_depth:
				_finish()

func _exit() -> void:
	# Hồi sinh: trả sprite, điều khiển, bất tử về như cũ
	var p := _player()
	if _sprite:
		_sprite.position.y = _sprite_y
		_sprite.visible = true
	if p.skill_caster:
		p.skill_caster.input_enabled = true
	p.set_invulnerable(false)

func _finish() -> void:
	_phase = Phase.DONE
	if _sprite:
		_sprite.visible = false
	finished.emit()
	EventBus.entity_died.emit(obj, null)

## Độ dài animation đang chạy (giây). Không có AnimationPlayer thì coi như 0.
func _animation_length(p: Node) -> float:
	var ap := p.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or ap.current_animation == "":
		return 0.0
	return ap.current_animation_length / maxf(ap.speed_scale, 0.01)
