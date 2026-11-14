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

## Cờ riêng của RIÊNG vùng này, khác với "flag" ở trên vì cờ kia dùng chung.
var _zone_flag := ""

func _ready() -> void:
	_zone_flag = "zone." + String(get_path()).md5_text().left(12)
	if once and WorldState.is_set(_zone_flag):
		queue_free()
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if flag == "" or not body.is_in_group(Constants.Groups.PLAYER):
		return
	if once:
		WorldState.set_flag(_zone_flag, true)
	if as_counter:
		WorldState.add_counter(flag)
	else:
		WorldState.set_flag(flag, true)
	if once:
		queue_free()
