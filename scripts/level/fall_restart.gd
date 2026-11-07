# res://scripts/level/fall_restart.gd
class_name FallRestart
extends Node

## Đặt một node này trong level: Player rơi thấp hơn kill_y (xuống biển, sông, hào…) thì chơi lại level.
## Dùng ngưỡng độ cao thay cho Area3D phủ mặt nước vì nước ở Wood là ô trống của GridMap
## (biển không có đáy, đáy sông ở y = -5): mọi chỗ đi được đều có mặt đất y ≥ 1, nên một ngưỡng
## dưới 0 bắt được mọi chỗ nước mà không phải vẽ vùng theo bản đồ.

## Độ cao (toạ độ thế giới, tính ở chân Player) mà dưới đó coi là đã rơi xuống nước.
## Wood: mặt đất thấp nhất y = 1, mặt biển ≈ -0.6, đáy sông y = -5. [Giả định] -0.5.
@export var kill_y := -0.5

var _triggered := false

func _physics_process(_delta: float) -> void:
	if _triggered:
		return
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player and player.global_position.y < kill_y:
		_triggered = true
		GameManager.restart_level()
