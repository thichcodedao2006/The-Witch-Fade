class_name TroughStep
extends RoutineStep

## Việc quanh máng nước: ngựa uống (DRINK), người nuôi đi múc (FETCH) rồi về đổ (REFILL).
## Còn nước thì chỉ ngựa có việc; máng cạn thì chỉ người nuôi có việc, việc còn lại tự bỏ qua.

enum Job { DRINK, FETCH, REFILL }

@export var trough: WaterTrough
@export var job := Job.DRINK

func begin(n: NPCCharacter) -> bool:
	return has_work() and super.begin(n)

func has_work() -> bool:
	assert(trough != null, "%s: chưa gán 'trough'" % name)
	return trough.needs_water != (job == Job.DRINK)

func update(n: NPCCharacter, delta: float) -> bool:
	var done := super.update(n, delta)
	if not _acting:
		return done
	match job:
		Job.DRINK:
			trough.drink(delta)
			return done or trough.needs_water
		Job.REFILL:
			trough.refill(delta)
			return done or not trough.needs_water
	return done
