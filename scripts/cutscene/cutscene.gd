class_name Cutscene
extends Node

## Một cảnh trong map. Khi cờ trigger_flag bật thì nhờ CutsceneDirector chiếu.
## Các bước là node con (CutsceneStep), chạy từ trên xuống, bước trước xong mới tới bước sau.

enum WorldMode {
	IGNORE_PLAYER,  ## Quái vẫn hoạt động (đánh NPC…) nhưng bỏ qua người chơi; người chơi không mất máu.
	FREEZE,         ## Quái và đạn đứng hình hoàn toàn.
	NONE,           ## Không can thiệp.
}

@export var trigger_flag := ""
## Tự chiếu ngay khi map load (màn mở đầu game), bỏ qua trigger_flag.
@export var play_on_ready := false
## Chỉ chiếu một lần, kể cả sau khi load lại checkpoint đã qua cảnh này.
@export var once := true
@export var world_mode := WorldMode.IGNORE_PLAYER

var _seen_flag := ""

func _ready() -> void:
	_seen_flag = "cutscene." + String(get_path()).md5_text().left(12)
	if once and WorldState.is_set(_seen_flag):
		queue_free()
		return
	if play_on_ready:
		# Deferred: đợi Player và các node anh em _ready xong (Player vào group).
		CutsceneDirector.play.call_deferred(self)
		return
	assert(trigger_flag != "", "%s: chưa đặt trigger_flag" % name)
	EventBus.flag_changed.connect(_on_flag_changed)

func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == trigger_flag and value:
		EventBus.flag_changed.disconnect(_on_flag_changed)
		CutsceneDirector.play(self)

func run_steps() -> void:
	for child in get_children():
		if child is CutsceneStep:
			await (child as CutsceneStep).run()

func mark_seen() -> void:
	if once:
		WorldState.set_flag(_seen_flag, true)
		queue_free()
