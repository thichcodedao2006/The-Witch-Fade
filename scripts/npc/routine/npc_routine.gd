class_name NPCRoutine
extends Node

## Lịch sinh hoạt của MỘT NPC: chạy lần lượt các RoutineStep con từ trên xuống, hết thì quay lại đầu.
## Bật khi có một trong các cờ active_flags (vd. làng đã được giải cứu). State "Routine" của NPC chạy lịch này;
## nói chuyện, gặp quái, cutscene thì ngắt, xong việc đó NPC làm tiếp bước đang dở.
##
##   VillageLife
##   ├── Spots            (các RoutineSpot)
##   └── Tên dân làng     (NPCRoutine)
##       ├── Bước 1       (RoutineStep / RestStep / ChatStep / TripStep)
##       └── Bước 2

@export var npc: NPCCharacter
## Có BẤT KỲ cờ nào trong đây là bắt đầu sinh hoạt. Trống = luôn sinh hoạt.
@export var active_flags: Array[String] = []

var _steps: Array[RoutineStep] = []
var _index := 0

func _ready() -> void:
	for c in get_children():
		if c is RoutineStep:
			_steps.append(c)
	if npc:
		npc.routine = self

func is_active() -> bool:
	if _steps.is_empty():
		return false
	return active_flags.is_empty() or active_flags.any(func(f: String) -> bool: return WorldState.is_set(f))

## Bắt đầu bước hiện tại, bước nào chưa làm được (hết chỗ, không tới lượt) thì bỏ qua.
## Trả về null khi cả vòng không có bước nào làm được.
func start_step() -> RoutineStep:
	for i in _steps.size():
		var step := _steps[_index]
		if step.begin(npc):
			return step
		advance()
	return null

func keeps_awake() -> bool:
	return _steps.any(func(s: RoutineStep) -> bool: return s.keeps_awake())

func advance() -> void:
	_index = (_index + 1) % _steps.size()
