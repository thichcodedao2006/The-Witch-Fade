# res://interaction/interactor.gd
class_name Interactor
extends Area3D

## Gắn trên Player. Trong các Interactable đang chạm, chọn cái GẦN NHẤT đang cho phép tương tác
## (Interactable.can_interact()) để hiện gợi ý; bấm E thì tương tác.
## Xét lại mỗi frame vật lý: vật đổi trạng thái (NPC bỏ chạy, cutscene bắt đầu, hết thoại…)
## thì gợi ý tự ẩn / hiện mà không cần bước ra rồi vào lại.

@export var interact_action: StringName = &"interact"

var current: Interactable = null
var _candidates: Array[Interactable] = []

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

func _on_area_entered(area: Area3D) -> void:
	var it := area as Interactable
	if it and not _candidates.has(it):
		_candidates.append(it)

func _on_area_exited(area: Area3D) -> void:
	_candidates.erase(area)

func _physics_process(_delta: float) -> void:
	var best: Interactable = null
	if _player_can_interact():
		var best_d := INF
		for i in range(_candidates.size() - 1, -1, -1):
			var it := _candidates[i]
			if not is_instance_valid(it):
				_candidates.remove_at(i)
				continue
			if not it.can_interact():
				continue
			var d := global_position.distance_squared_to(it.global_position)
			if d < best_d:
				best_d = d
				best = it
	if best == current:
		return
	if current and is_instance_valid(current):
		current.hide_interact()
	current = best
	if current:
		current.show_interact()

func _unhandled_input(event: InputEvent) -> void:
	if current and is_instance_valid(current) and event.is_action_pressed(interact_action):
		get_viewport().set_input_as_handled()
		current.interact(owner as Node3D)

## Người chơi chết thì không tương tác gì nữa.
func _player_can_interact() -> bool:
	var h := owner.get_node_or_null("HealthComponent") as HealthComponent if owner else null
	return h == null or not h.is_dead
