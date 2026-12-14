class_name BossReengageZone
extends Area3D

## Vùng kích hoạt tái đấu Boss (từ lần thứ 2 trở đi sau khi người chơi chết & quay lại phòng):
## - Bỏ qua cutscene mở màn dài dòng.
## - Tự động đóng hàng rào khóa cửa phòng + cho Boss gầm nhẹ, đáp xuống giữa sân và vào trận ngay.

@export var boss: EnemyCharacter
@export var barrier: BossArenaBarrier
@export var landing_point: Node3D
@export var intro_done_flag := "moc.hive.queen_intro"
@export var defeat_flag := "moc.miniboss.defeated"

var _triggered := false


func _ready() -> void:
	if defeat_flag != "" and WorldState.is_set(defeat_flag):
		queue_free()
		return
	# Chỉ kích hoạt ở các lần quay lại sau (intro đã xem từ lần trước khi nạp scene).
	# Lần đầu vào phòng: QuestIntroZone + QueenIntroCutScene đảm nhiệm hoàn toàn.
	if intro_done_flag != "" and not WorldState.is_set(intro_done_flag):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered or not body.is_in_group(Constants.Groups.PLAYER):
		return
	if CutsceneDirector.is_playing():
		return
	if defeat_flag != "" and WorldState.is_set(defeat_flag):
		queue_free()
		return
	if boss == null or not is_instance_valid(boss):
		return
	if boss.health and boss.health.is_dead:
		return
	if boss.has_method("is_boss_fight_active") and boss.is_boss_fight_active():
		return

	_triggered = true
	if boss.has_method("play_quick_reengage"):
		boss.play_quick_reengage(landing_point, barrier)
	elif barrier:
		barrier.seal(true)
