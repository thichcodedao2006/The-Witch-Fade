extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/touch_controls_check.gd
# Kiểm tra điều khiển cảm ứng bằng sự kiện chạm giả: đi / chạy, đánh nhiều ngón, ngắm và hủy chiêu,
# đổi hệ, mở các bảng, và HUD trả về đúng chỗ khi quay lại phím chuột.
# Thêm "-- <thư mục>" để chụp từng màn (cần chạy có cửa sổ, vd. --resolution 1688x780).

func _initialize() -> void:
	_run.call_deferred()


## Script chạy bằng -s được biên dịch trước autoload, nên phần thử nằm ở file riêng, nạp lúc này.
func _run() -> void:
	root.add_child((load("res://scripts/tests/touch_controls_scenario.gd") as GDScript).new())
