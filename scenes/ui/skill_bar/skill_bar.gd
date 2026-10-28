class_name SkillBar
extends CanvasLayer

## Thanh skill (HUD): dựng ô theo SkillCaster.get_bar_entries() (đòn nền · ô skill · tối thượng).
## Chỉ đọc qua API công khai của SkillCaster; không biết tên action hay biến nội bộ.
## Không gán `caster` thì tự tìm node SkillCaster trên nút đầu tiên của group `player_group`.

@export var slot_scene: PackedScene = preload("res://scenes/ui/skill_bar/skill_slot.tscn")
@export var caster: SkillCaster
@export var player_group: StringName = &"player"
## Khoảng trống trước ô tối thượng.
@export var ultimate_gap := 6.0

@onready var _row: HBoxContainer = $Root/Row

func _ready() -> void:
	if caster == null:
		await get_tree().process_frame         # chờ player sẵn sàng
		caster = _find_caster()
	build()

## Dựng lại các ô (gọi lại khi đổi skill trong thanh).
func build() -> void:
	for c in _row.get_children():
		c.queue_free()
	if caster == null:
		push_warning("SkillBar: không tìm thấy SkillCaster")
		return
	for entry in caster.get_bar_entries():
		if entry.is_ultimate:
			var gap := Control.new()
			gap.custom_minimum_size.x = ultimate_gap
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_row.add_child(gap)
		_add_slot(entry.data, entry.action, entry.is_ultimate)

func _add_slot(data: SkillData, action: StringName, is_ultimate := false) -> void:
	var slot: SkillSlot = slot_scene.instantiate()
	_row.add_child(slot)
	slot.setup(caster, data, action, is_ultimate)

func _find_caster() -> SkillCaster:
	var player := get_tree().get_first_node_in_group(player_group)
	return player.get_node_or_null("SkillCaster") as SkillCaster if player else null
