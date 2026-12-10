class_name Cutscene
extends Node

## Một cảnh trong map. Khi cờ trigger_flag bật thì nhờ CutsceneDirector chiếu.
## Các bước là node con (CutsceneStep), chạy từ trên xuống, bước trước xong mới tới bước sau.

## Giữ nguyên thứ tự: giá trị lưu trong .tscn là số (0, 1, 2).
enum WorldMode {
	IGNORE_PLAYER,  ## Quái vẫn hoạt động nhưng bỏ qua người chơi; người chơi không mất máu.
					## Chỉ dùng cho cảnh CẦN quái hành động: quái vây làng, boss ra mắt…
	FREEZE,         ## Quái và đạn dừng logic, giữ nguyên mục tiêu (animation vẫn chạy nếu
					## animate_when_held); người chơi không mất máu. Hết cảnh chạy tiếp như cũ.
	NONE,           ## Không can thiệp.
}

## Tắt: cảnh không chiếu và không đánh dấu "đã xem" (bật lại là chiếu như cũ).
## Dùng khi test, vd. bỏ qua cutscene mở đầu mỗi lần chạy game.
@export var enabled := true
@export var trigger_flag := ""
## Tự chiếu ngay khi map load (màn mở đầu game), bỏ qua trigger_flag.
@export var play_on_ready := false
## Chỉ chiếu một lần, kể cả sau khi load lại checkpoint đã qua cảnh này.
@export var once := true
@export var world_mode := WorldMode.FREEZE
## Tắt nếu cảnh ngắn, không cần ẩn HUD gameplay (máu, minimap, ô skill…).
@export var hides_hud := true
## Tên cờ "đã chiếu" cố định (vd. "moc_village_siege"). Trống: dùng đường dẫn node (đổi tên node là mất).
@export var save_id := ""

var _seen_flag := ""

func _ready() -> void:
	if not enabled:
		queue_free()
		return
	_seen_flag = "cutscene." + (save_id if save_id != "" else String(get_path()).md5_text().left(12))
	if once and WorldState.is_set(_seen_flag):
		queue_free()
		return
	if play_on_ready:
		# Deferred: đợi Player và các node anh em _ready xong (Player vào group).
		_play_when_ready.call_deferred()
		return
	assert(trigger_flag != "", "%s: chưa đặt trigger_flag" % name)
	EventBus.flag_changed.connect(_on_flag_changed)

## Đang vào map qua GameManager (load + làm nóng shader dưới màn đen) thì chờ xong mới chiếu,
## tránh bước FadeIn làm sáng màn hình khi camera làm nóng còn đang quay.
func _play_when_ready() -> void:
	while GameManager.is_changing_area():
		await get_tree().process_frame
	if is_inside_tree():
		CutsceneDirector.play(self)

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
