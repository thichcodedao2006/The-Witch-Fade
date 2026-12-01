class_name BossIntroStep
extends CutsceneStep

## Chạy hoạt ảnh mở màn của một boss (Ong chúa, Mộc Hươu…), tùy chọn bay/di chuyển
## tới landing_point (vd. BossArenaCenter), rồi mở trạng thái chiến đấu.
## Hợp đồng với boss: có hàm play_intro(landing_point: Node3D) và start_boss_fight().

@export var boss: EnemyCharacter
## Điểm đích boss tiến tới trong cutscene (để trống nếu boss đứng tại chỗ).
@export var landing_point: Node3D
## Bật trạng thái chiến đấu + Boss_Bar ngay khi kết thúc bước này.
@export var start_fight_after := true

func run() -> void:
	if boss == null or not is_instance_valid(boss):
		push_warning("%s: chưa gán boss hoặc boss không còn tồn tại" % name)
		return
	if boss.health and boss.health.is_dead:
		return
	if boss.has_method("play_intro"):
		await boss.play_intro(landing_point)
	else:
		push_warning("%s: boss '%s' không có hàm play_intro()" % [name, boss.name])
	if start_fight_after and is_instance_valid(boss) and boss.has_method("start_boss_fight"):
		boss.start_boss_fight()
