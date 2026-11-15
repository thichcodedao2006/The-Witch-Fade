class_name FlagObjective
extends QuestObjective

## Mục tiêu do thứ khác báo kết quả qua WorldState: nói chuyện xong, tới nơi,
## kích hoạt tế đàn, minigame chấm điểm xong…
##
## Để trống "flag" thì dùng cờ riêng "quest.<id>.obj.<n>", bật bằng
## [signal arg="quest:objective:mq_moc_01:1"] trong timeline Dialogic
## hoặc bằng QuestZone đặt trong map.

@export var flag := ""
## > 1 khi cờ là counter, vd. 3 dấu vết Mộc Hươu dùng chung "moc.traces".
@export var required_count := 1

func get_required() -> int:
	return maxi(1, required_count)

func get_progress(quest_id: StringName, index: int) -> int:
	var f := flag if flag != "" else get_own_flag(quest_id, index)
	var value: Variant = WorldState.get_flag(f, 0)
	if typeof(value) == TYPE_BOOL:
		return 1 if value else 0
	return int(value)
