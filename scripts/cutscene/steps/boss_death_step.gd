class_name BossDeathStep
extends CutsceneStep

## Bước cutscene hạ gục Boss: gọi play_death_cinematic() (bay lảo đảo về giữa sân + ngã xuống + tan biến)
## kết hợp điều khiển quỹ đạo lượn cung của death_cam ngay bên trong lòng đấu trường.

@export var boss: EnemyCharacter
## Tâm đấu trường (vd. BossArenaCenter): Ong Chúa bay lảo đảo kéo về điểm này để không bị kẹt sát tường.
@export var arena_center: Node3D
## Camera riêng trong lòng đấu trường (vd. QueenDeathCam) chạy quỹ đạo lượn cung nhẹ + thu cận dần.
@export var death_cam: PhantomCamera3D


func run() -> void:
	if boss == null or not is_instance_valid(boss):
		push_warning("%s: chưa gán boss" % name)
		return
	if boss.has_method("play_death_cinematic"):
		await boss.play_death_cinematic(arena_center, death_cam)
	else:
		push_warning("%s: boss '%s' không có hàm play_death_cinematic()" % [name, boss.name])
