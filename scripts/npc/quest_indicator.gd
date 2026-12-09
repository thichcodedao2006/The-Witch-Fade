class_name QuestIndicator
extends Label3D

## Dấu "!" (có nhiệm vụ mới) / "?" (trả nhiệm vụ) lơ lửng trên đầu NPC.
## Đọc NPCDialog.marker của hội thoại NPC sẽ nói tiếp theo; màu theo NPCDialog.quest_id:
## nhiệm vụ chính = đỏ, nhiệm vụ phụ = xanh lá, không ghi quest_id = vàng.

const MAIN_COLOR := Color("#FF4A3D")
const SIDE_COLOR := Color("#5BE36A")
const DEFAULT_COLOR := Color("#FFD34D")

@export var new_quest_text := "!"
@export var turn_in_text := "?"
@export var bob_height := 0.08
@export var bob_speed := 3.0
## Bao lâu kiểm tra lại cờ một lần (giây).
@export var refresh_interval := 0.25

var _npc: NPCCharacter
var _marker := NPCDialog.Marker.NONE
var _color := DEFAULT_COLOR
var _quest_id: StringName = &""
var _base_y := 0.0
var _timer := 0.0

## Màu dấu của một nhiệm vụ (dùng chung cho QuestTarget và minimap).
static func color_for_quest(quest_id: StringName) -> Color:
	if quest_id == &"":
		return DEFAULT_COLOR
	var q: QuestData = QuestDB.get_quest(quest_id)
	if q == null:
		return DEFAULT_COLOR
	return MAIN_COLOR if q.type == QuestData.Type.MAIN else SIDE_COLOR

## Nhiệm vụ khám phá thì không đưa lên bản đồ.
static func is_exploration(quest_id: StringName) -> bool:
	if quest_id == &"":
		return false
	var q: QuestData = QuestDB.get_quest(quest_id)
	return q != null and q.exploration

func _ready() -> void:
	_npc = get_parent() as NPCCharacter
	_base_y = position.y
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	add_to_group(Constants.Groups.QUEST_TARGET)
	_refresh()

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = refresh_interval
		_refresh()
	if visible:
		position.y = _base_y + sin(Time.get_ticks_msec() / 1000.0 * bob_speed) * bob_height

func _refresh() -> void:
	var d: NPCDialog = null
	# Đang nói chuyện thì ẩn dấu
	if _npc and is_instance_valid(_npc) and _npc.talk_partner == null:
		d = _npc.pick_dialog()
	_marker = d.marker if d else NPCDialog.Marker.NONE
	_color = color_for_quest(d.quest_id) if d else DEFAULT_COLOR
	_quest_id = d.quest_id if d else &""
	match _marker:
		NPCDialog.Marker.NEW_QUEST:
			text = new_quest_text
		NPCDialog.Marker.TURN_IN:
			text = turn_in_text
	modulate = _color
	visible = _marker != NPCDialog.Marker.NONE

## HudBinder đọc để vẽ lên minimap. {} = không vẽ.
## "!" → icon hình thoi (nhận nhiệm vụ mới); "?" → chấm tròn (nơi cần đến).
func get_minimap_marker() -> Dictionary:
	if not visible or is_exploration(_quest_id):
		return {}
	var kind := "new_quest" if _marker == NPCDialog.Marker.NEW_QUEST else "goal"
	return {"kind": kind, "pos": Vector2(global_position.x, global_position.z), "color": _color}
