class_name TWFTouchAim
extends Node
## Ngắm cho điều khiển cảm ứng: đặt điểm ngắm cho SkillCaster thay con trỏ chuột.
## - Chỉ chạm: tự ngắm quái gần nhất, không có quái thì bắn theo hướng nhân vật đang nhìn.
## - Kéo nút chiêu: ngắm theo hướng kéo, kéo càng xa điểm rơi càng xa.

## Tự ngắm quái trong tầm này (m).
@export var auto_range := 12.0
## Tầm ngắm của chiêu không khai báo tầm (m).
@export var default_range := 6.0
## Bao lâu dò lại quái gần nhất một lần (giây). Giữa hai lần vẫn bám theo con đang ngắm.
@export var search_interval := 0.1
## Thả nút rồi vẫn giữ hướng kéo chừng này giây, đủ cho chiêu bay ra đúng hướng.
@export var manual_hold := 0.25

var caster: SkillCaster:
	set(v):
		if caster and is_instance_valid(caster) and caster != v:
			caster.aim_point_override = null
		caster = v
var enabled := false:
	set(v):
		enabled = v
		if not v:
			clear_manual()
			if caster and is_instance_valid(caster):
				caster.aim_point_override = null

var _target: EnemyCharacter         # quái đang tự ngắm
var _search_at := 0.0
var _manual := Vector2.ZERO          # hướng kéo trên màn hình, độ dài 0..1
var _manual_until := -1.0            # < 0: ngón còn giữ, chưa hẹn giờ bỏ

func _ready() -> void:
	process_physics_priority = -10   # chạy trước SkillCaster trong cùng khung vật lý

func _exit_tree() -> void:
	if caster and is_instance_valid(caster):
		caster.aim_point_override = null

func set_manual(direction: Vector2) -> void:
	_manual = direction.limit_length(1.0)
	_manual_until = -1.0
	_apply()

func release_manual() -> void:
	_manual_until = _now() + manual_hold

func clear_manual() -> void:
	_manual = Vector2.ZERO
	_manual_until = -1.0

func _physics_process(_delta: float) -> void:
	if _manual_until >= 0.0 and _now() > _manual_until:
		clear_manual()
	_apply()

func _apply() -> void:
	if not enabled or caster == null or not is_instance_valid(caster):
		return
	caster.aim_point_override = _aim_point()

func _aim_point() -> Vector3:
	var body := caster.get_parent() as BaseCharacter
	var origin := body.global_position
	if _manual != Vector2.ZERO:
		var dir := Vector3(_manual.x, 0.0, _manual.y)
		return _on_ground(body, origin + dir * _current_range())
	if _now() >= _search_at or not _can_aim_at(_target):
		_search_at = _now() + search_interval
		_target = _nearest_enemy(origin)
	if _target:
		return _target.global_position
	return _on_ground(body, origin + body.forward() * _current_range() * 0.6)

func _on_ground(body: BaseCharacter, p: Vector3) -> Vector3:
	return Ground.snap(body, p, caster.ground_mask)

func _current_range() -> float:
	var data := caster.get_aiming_skill()
	return data.target_range if data and data.target_range > 0.0 else default_range

func _nearest_enemy(origin: Vector3) -> EnemyCharacter:
	var best: EnemyCharacter = null
	var best_dist := auto_range * auto_range
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var enemy := n as EnemyCharacter
		if not _can_aim_at(enemy):
			continue
		var d := enemy.global_position.distance_squared_to(origin)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best

func _can_aim_at(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and enemy.is_visible_in_tree() and not (enemy.health and enemy.health.is_dead)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
