class_name InspectableObject
extends Node3D

## Vật thể kiểm tra dấu vết / kể chuyện môi trường (xe hàng hỏng, biển cảnh báo, vết sáp ong...).
## Bấm E để chạy Dialogic timeline ngắn giữa witch & entity; có thể lưu trạng thái đã đọc vào WorldState.

signal inspected(obj: InspectableObject)

@export_group("Component")
@export var interactable: Interactable
@export var visuals: Node3D

@export_group("Hội thoại & Cờ")
## Chữ gợi ý hiện trên đầu vật thể (vd. "Kiểm tra", "Đọc biển báo").
@export var prompt_text: String = "Kiểm tra"
## Timeline Dialogic chạy lần đầu kiểm tra.
@export var timeline: String = ""
## Timeline rút gọn chạy ở các lần kiểm tra sau (để trống = chạy lại timeline chính).
@export var repeat_timeline: String = ""
## true: chỉ kiểm tra 1 lần duy nhất rồi tắt gợi ý vĩnh viễn.
@export var one_shot: bool = false
## Cờ ghi nhận đã kiểm tra xong. Để trống sẽ tự sinh theo đường dẫn node.
@export var inspected_flag: String = ""
## Cờ thưởng / dấu vết tùy chọn được bật sau khi đọc xong.
@export var reward_flag: String = ""
@export var reward_as_counter: bool = false
## Cờ kích hoạt sự kiện / cutscene tùy chọn (chỉ bật nếu require_quest_active rỗng hoặc đang active).
@export var event_trigger_flag: String = ""
@export var require_quest_active: StringName = &""

var _resolved_flag: String = ""
var _busy: bool = false


func _ready() -> void:
	add_to_group(Constants.Groups.INTERACTABLE)
	_resolved_flag = inspected_flag if inspected_flag != "" else ("inspect." + String(get_path()).md5_text().left(12))

	if interactable != null:
		interactable.prompt_text = prompt_text
		interactable.interacted.connect(_on_interacted)
	else:
		push_warning("InspectableObject '%s': chưa gán interactable" % name)

	if one_shot and WorldState.is_set(_resolved_flag):
		_disable_interactable()


func _on_interacted(_by: Node3D) -> void:
	if _busy or DialogManager.is_running() or CutsceneDirector.is_playing():
		return

	var already_done := WorldState.is_set(_resolved_flag)
	if one_shot and already_done:
		return

	var chosen := repeat_timeline if (already_done and repeat_timeline != "") else timeline
	if chosen == "":
		push_warning("InspectableObject '%s': chưa gán timeline" % name)
		return

	_busy = true
	DialogManager.start(chosen)
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == chosen:
			break

	if not is_inside_tree():
		return

	if not already_done:
		WorldState.set_flag(_resolved_flag, true)
		if reward_flag != "":
			if reward_as_counter:
				WorldState.add_counter(reward_flag)
			else:
				WorldState.set_flag(reward_flag, true)

	if event_trigger_flag != "" and not WorldState.is_set(event_trigger_flag):
		if require_quest_active == &"" or QuestManager.is_active(require_quest_active):
			WorldState.set_flag(event_trigger_flag, true)

	inspected.emit(self)

	if one_shot:
		_disable_interactable()
	_busy = false


func _disable_interactable() -> void:
	if interactable != null:
		interactable.enabled = false
		interactable.set_deferred("monitoring", false)
		interactable.set_deferred("monitorable", false)
