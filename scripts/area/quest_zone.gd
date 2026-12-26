class_name QuestZone
extends Area3D

## Vùng bật cờ WorldState khi người chơi bước vào: dấu vết Mộc Hươu,
## lối vào Khu rừng 2, điểm tế đàn, điểm kích hoạt phục kích…
## Mục tiêu FlagObjective đọc cờ đó mà không cần biết vùng này tồn tại.

## Cờ (hoặc counter) mà nhiệm vụ đọc. Nhiều vùng có thể dùng chung một cờ.
@export var flag := ""
## Cộng dồn thay vì bật bool — dùng khi nhiều vùng chung một cờ đếm,
## vd. 3 dấu vết đều cộng vào "moc.traces" để nhật ký hiện 2/3.
@export var as_counter := false
## Chỉ ăn một lần, kể cả sau khi rời map rồi quay lại.
@export var once := true
## Chỉ ăn khi MỌI cờ này đã bật. Nếu người chơi đang đứng sẵn trong vùng
## lúc cờ cuối cùng bật thì cũng tính luôn, không cần bước ra rồi vào lại.
@export var require_flags: Array[String] = []
## Tên cờ "đã ăn" cố định. Trống: dùng đường dẫn node.
@export var save_id := ""

@export_group("Hội thoại")
## Timeline Dialogic mở khi vùng ăn. Vùng chỉ tính là "đã ăn" khi thoại KẾT THÚC,
## thoát game giữa chừng thì lần sau vào lại vẫn chạy.
@export var timeline := ""
## Đợi bao lâu mới mở thoại (để con quái cuối chơi xong animation chết).
@export var dialog_delay := 0.0
## Câu ngắn cú nói bằng bong bóng, mỗi phần tử một bong bóng.
@export var owl_lines: Array[String] = []

## Cờ riêng của RIÊNG vùng này, khác với "flag" ở trên vì cờ kia dùng chung.
var _zone_flag := ""
## Chặn bắn hai lần (body_entered + flag_changed cùng frame, hoặc đang chờ thoại).
var _fired := false


func _ready() -> void:
	_zone_flag = "zone." + (save_id if save_id != "" else String(get_path()).md5_text().left(12))
	if once and WorldState.is_set(_zone_flag):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	if not require_flags.is_empty():
		EventBus.flag_changed.connect(_on_flag_changed)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(Constants.Groups.PLAYER):
		_try_fire()

## Trường hợp người chơi đã đứng sẵn trong vùng khi điều kiện vừa đủ.
func _on_flag_changed(changed: String, _value: Variant) -> void:
	if not require_flags.has(changed):
		return
	for body in get_overlapping_bodies():
		if body.is_in_group(Constants.Groups.PLAYER):
			_try_fire()
			return

func _requirements_met() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	return true

## Vùng khác dùng chung save_id đã ăn rồi (vd. cú nhắc ở mọi thân cây khô chỉ nói 1 lần).
func _already_done() -> bool:
	return once and WorldState.is_set(_zone_flag)

func _try_fire() -> void:
	if _fired or (flag == "" and timeline == "" and owl_lines.is_empty()) or not _requirements_met():
		return
	if _already_done():
		queue_free()
		return
	_fired = true
	if timeline != "":
		var played: bool = await _play_dialog()
		if not is_inside_tree():
			return                       # đổi map giữa chừng
		if not played:
			queue_free()
			return
	for line in owl_lines:
		EventBus.owl_hint_requested.emit(line)
	if once:
		WorldState.set_flag(_zone_flag, true)
	if flag != "":
		if as_counter:
			WorldState.add_counter(flag)
		else:
			WorldState.set_flag(flag, true)
	if once:
		queue_free()
	else:
		_fired = false

## Trả về false nếu trong lúc chờ, một vùng cùng save_id đã nói xong.
func _play_dialog() -> bool:
	if dialog_delay > 0.0:
		await get_tree().create_timer(dialog_delay).timeout
	# Đang có thoại hoặc cutscene khác thì xếp hàng chờ, không bị nuốt mất.
	while DialogManager.is_running() or CutsceneDirector.is_playing():
		await get_tree().process_frame
	if _already_done():
		return false
	DialogManager.start(timeline)
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == timeline:
			break
	return true
