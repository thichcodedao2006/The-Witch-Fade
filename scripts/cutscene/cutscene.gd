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

@export_group("Bỏ qua")
## Cho phép giữ Esc để bỏ qua cảnh (hiện lời nhắc góc phải dưới).
@export var skippable := false
## Giữ bao lâu (giây) thì bỏ qua.
@export var skip_hold_time := 1.0
## Tên các bước (node con) chạy lại khi bỏ qua, theo thứ tự, để đưa cảnh về trạng thái cuối
## (hiện Player, đóng vòng phép, trả zoom, gỡ dải đen…). Chạy dưới màn đen, thời gian được rút ngắn.
@export var skip_step_names: PackedStringArray = []
## Cờ WorldState bật khi bỏ qua (thay cho cờ mà thoại / bước bị bỏ lẽ ra sẽ bật).
@export var skip_flags: PackedStringArray = []

var _seen_flag := ""
var _skipped := false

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
	var prompt: SkipHoldPrompt = null
	if skippable:
		prompt = SkipHoldPrompt.new()
		prompt.hold_time = skip_hold_time
		prompt.skipped.connect(_on_skip)
		add_child(prompt)
	for child in get_children():
		if _skipped:
			break
		if child is CutsceneStep:
			await _run_step(child as CutsceneStep)
	if is_instance_valid(prompt):
		prompt.queue_free()
	if _skipped:
		await _finish_skip()

## Chạy một bước nhưng thôi chờ ngay khi người chơi bỏ qua (bước đó chạy nốt ở nền).
func _run_step(step: CutsceneStep) -> void:
	if not skippable:
		await step.run()
		return
	var state := {"done": false}
	_run_tracked(step, state)
	while not state.done and not _skipped:
		await get_tree().process_frame

func _run_tracked(step: CutsceneStep, state: Dictionary) -> void:
	await step.run()
	state.done = true

func _on_skip() -> void:
	if _skipped:
		return
	_skipped = true
	for child in get_children():
		if child is CutsceneStep:
			(child as CutsceneStep).skipped = true

## Màn đen → dừng thoại → bật cờ → chạy nhanh các bước kết thúc → sáng lại.
func _finish_skip() -> void:
	await GameManager.fade_to(1.0, 0.25)
	DialogManager.stop()
	for f in skip_flags:
		WorldState.set_flag(f, true)
	for step_name in skip_step_names:
		var step := get_node_or_null(NodePath(step_name)) as CutsceneStep
		if step == null:
			push_warning("%s: không có bước '%s' để chạy khi bỏ qua" % [name, step_name])
			continue
		_shorten(step)
		step.run()                               # không chờ: các bước chạy gần như cùng lúc
	await get_tree().create_timer(0.35).timeout
	await CutsceneDirector.release_camera()     # trả camera dưới màn đen, không thấy cú lia
	await GameManager.fade_to(0.0, 0.5)

## Rút ngắn bước khi chạy dưới màn đen: không chớp sáng, tween ngắn, không chờ anim.
func _shorten(step: CutsceneStep) -> void:
	if "duration" in step:
		step.set("duration", minf(float(step.get("duration")), 0.15))
	if "white_fade" in step:
		step.set("white_fade", 0.0)
	if "flash_strength" in step:
		step.set("flash_strength", 0.0)
	if "wait_time" in step:
		step.set("wait_time", 0.0)

func mark_seen() -> void:
	if once:
		WorldState.set_flag(_seen_flag, true)
		queue_free()
