# res://interaction/interactable.gd
class_name Interactable
extends Area3D

## Gắn lên vật tương tác được. Vật chứa nối signal interacted để quyết định làm gì.

signal interacted(by: Node3D)

## Chữ gợi ý, vd. "Nói chuyện", "Nhặt", "Đọc".
@export var prompt_text := "Tương tác"
## Tên vật hiện dưới gợi ý, vd. "Sạp cá". NPC tự lấy tên trong data nên để trống.
@export var target_name := ""
## Điểm hiện gợi ý (Marker3D trên đầu vật). Trống: dùng chính vùng này.
@export var prompt_marker: Node3D
@export var enabled := true

var base: BaseCharacter
## Điều kiện riêng của vật chứa (vd. NPC: đang yên, có thoại mở khóa). Trống = luôn được.
var condition: Callable = Callable()

func _ready() -> void:
	var root = owner
	if root != null:
		base = owner as BaseCharacter

func show_interact() -> void:
	var name_text := target_name
	var npc_base: NPCCharacter
	if base != null:
		npc_base = base as NPCCharacter
	if npc_base != null:
		name_text = npc_base.data.display_name
	if enabled:
		EventBus.interact_prompt_shown.emit(prompt_marker if prompt_marker else self, prompt_text, name_text)

func hide_interact() -> void:
	EventBus.interact_prompt_hidden.emit()

## Lúc này có cho tương tác không. Interactor hỏi mỗi frame vật lý để hiện / ẩn gợi ý.
## Chung cho mọi vật: không tương tác khi đang chiếu cutscene, đang thoại hoặc đang chuyển khu vực.
func can_interact() -> bool:
	if not enabled:
		return false
	if CutsceneDirector.is_playing() or DialogManager.is_running() or GameManager.is_changing_area():
		return false
	return not condition.is_valid() or bool(condition.call())

func interact(by: Node3D) -> void:
	if can_interact():
		interacted.emit(by)
