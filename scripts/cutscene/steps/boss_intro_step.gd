class_name BossIntroStep
extends CutsceneStep

## Điều phối các nhịp mở màn của boss (Ong chúa, Mộc Hươu…):
## - FULL: giữ tương thích cũ (gầm + bay xuống + bắt đầu trận).
## - ROAR_AND_SEAL_CAST: nhịp 1 (thị uy gầm vang + sóng xung kích + giơ cánh triệu hồi khóa cửa).
## - DESCEND_AND_START: nhịp 3 (lao xuống landing_point + sóng đáp đất + vào trận).

enum Mode { FULL, ROAR_AND_SEAL_CAST, DESCEND_AND_START }

@export var boss: EnemyCharacter
@export var mode: Mode = Mode.FULL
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

	match mode:
		Mode.ROAR_AND_SEAL_CAST:
			if boss.has_method("play_intro_roar"):
				await boss.play_intro_roar()
			if is_instance_valid(boss) and boss.has_method("play_intro_seal_cast"):
				await boss.play_intro_seal_cast()
		Mode.DESCEND_AND_START:
			if boss.has_method("play_intro_descend"):
				await boss.play_intro_descend(landing_point)
			elif boss.has_method("play_intro"):
				await boss.play_intro(landing_point)
			if start_fight_after and is_instance_valid(boss) and boss.has_method("start_boss_fight"):
				boss.start_boss_fight()
		_:
			if boss.has_method("play_intro"):
				await boss.play_intro(landing_point)
			else:
				push_warning("%s: boss '%s' không có hàm play_intro()" % [name, boss.name])
			if start_fight_after and is_instance_valid(boss) and boss.has_method("start_boss_fight"):
				boss.start_boss_fight()
