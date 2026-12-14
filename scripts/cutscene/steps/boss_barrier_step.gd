class_name BossBarrierStep
extends CutsceneStep

## Bước cutscene đóng (seal) hoặc mở tan vỡ (unseal) hàng rào phòng Boss.

@export var barrier: BossArenaBarrier
@export var seal_barrier := true
@export var animate := true
@export var hold_after := 0.35


func run() -> void:
	if barrier == null or not is_instance_valid(barrier):
		push_warning("%s: chưa gán barrier" % name)
		return
	if seal_barrier:
		await barrier.seal(animate)
	else:
		await barrier.unseal(animate)
	if hold_after > 0.0:
		await get_tree().create_timer(hold_after).timeout
