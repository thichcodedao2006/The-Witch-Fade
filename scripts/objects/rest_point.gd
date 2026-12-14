class_name RestPoint
extends Node3D

## Điểm nghỉ: người chơi tương tác → đặt điểm hồi sinh tại đây, hồi đầy máu / mana / stamina, lưu game.
##
##   RestPoint (script này)
##   ├── (hình: Sprite3D / mesh)
##   ├── Interactable        (interactable.tscn + CollisionShape3D)
##   └── RespawnPoint        (Marker3D: chỗ người chơi đứng khi hồi sinh, đặt trên mặt đất)

signal rested(by: Node3D)

@export var interactable: Interactable
## Chỗ xuất hiện khi hồi sinh. Trống: dùng vị trí node này.
@export var respawn_marker: Node3D
## Tên cố định để nhận biết (vd. "moc_village_well"). Không phụ thuộc tên / vị trí node.
@export var checkpoint_id := ""
@export var prompt_text := "Nghỉ ngơi"
@export var save_slot := 0
## Timeline chạy khi nghỉ (tùy chọn). Trống: chỉ hiện thông báo.
@export var timeline := ""

func _ready() -> void:
	if interactable:
		interactable.prompt_text = prompt_text
		interactable.interacted.connect(_on_interacted)
	else:
		push_warning("%s: chưa gán Interactable" % name)

func is_active_checkpoint() -> bool:
	return checkpoint_id != "" and String(WorldState.get_flag(GameManager.F_CP_ID, "")) == checkpoint_id

func _on_interacted(by: Node3D) -> void:
	var pos := respawn_marker.global_position if respawn_marker else global_position
	GameManager.set_checkpoint(checkpoint_id, pos)
	GameManager.heal_player_full(by)
	rested.emit(by)
	if timeline != "":
		DialogManager.start(timeline)
		await DialogManager.dialog_ended
	var ok := SaveManager.save_game(save_slot)
	EventBus.toast_requested.emit(null, "Đã nghỉ ngơi",
		"Đã lưu tiến trình" if ok else "Không lưu được tiến trình", "normal")
