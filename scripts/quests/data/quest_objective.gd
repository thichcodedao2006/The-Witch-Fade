class_name QuestObjective
extends Resource

## Lớp cơ sở của mọi mục tiêu. Loại mục tiêu nào cần thêm dữ liệu thì extends,
## không thêm trường vào đây.
##
## QUAN TRỌNG: Resource này được nạp MỘT lần và dùng chung cho cả ván chơi —
## tuyệt đối không giữ tiến độ trong biến thành viên. Mọi hàm nhận
## (quest_id, index) để tự tra tiến độ từ WorldState / ItemInventory.

## Dòng chữ trong nhật ký, vd. "Đánh bại bầy Ong trước cổng làng".
@export var description := ""
## Chỉ hiện trong nhật ký khi các mục tiêu trước đã xong (tránh lộ cốt truyện).
@export var hidden_until_reached := false
## Không bao giờ hiện trong tracker / nhật ký khi quest đang làm.
## Dùng cho bước "bí mật" (tự quay về làng, sự kiện bất ngờ…).
@export var always_hidden := false

## Số đã đạt được. Lớp con bắt buộc ghi đè.
func get_progress(_quest_id: StringName, _index: int) -> int:
	return 0

## Số cần đạt. Loại bool (cờ, minigame) để nguyên 1.
func get_required() -> int:
	return 1

func is_complete(quest_id: StringName, index: int) -> bool:
	return get_progress(quest_id, index) >= get_required()

## Nhật ký hiện "2/3" hay chỉ hiện dấu tích.
func shows_counter() -> bool:
	return get_required() > 1

## Gọi lúc người chơi NHẬN nhiệm vụ. Nơi lưu mốc ban đầu nếu cần.
func on_started(_quest_id: StringName, _index: int) -> void:
	pass

## Gọi lúc TRẢ nhiệm vụ. Nơi trừ vật phẩm nếu loại đó phải nộp.
func on_turned_in(_quest_id: StringName, _index: int) -> void:
	pass

## Cờ riêng của mục tiêu, dùng khi nó không có nguồn dữ liệu nào khác.
func get_own_flag(quest_id: StringName, index: int) -> String:
	return "quest.%s.obj.%d" % [quest_id, index]
