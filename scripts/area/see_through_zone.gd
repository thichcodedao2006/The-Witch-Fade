# res://shaders/see_through_zone.gd
class_name SeeThroughZone
extends Area3D

## Vùng bật khoét lỗ (rừng rậm…). Người chơi ở trong vùng thì vật cản che con cáo mới được khoét;
## ở ngoài mọi vùng thì cây, đá, nhà hiện bình thường.
## Thiết lập: Collision Layer trống, Collision Mask = layer thân người chơi.

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	var target := _target_of(body)
	if target:
		target.add_zone(self)

func _on_body_exited(body: Node3D) -> void:
	var target := _target_of(body)
	if target:
		target.remove_zone(self)

func _target_of(body: Node3D) -> SeeThroughTarget:
	if not body.is_in_group(Constants.Groups.PLAYER):
		return null
	return body.get_node_or_null("SeeThroughPoint") as SeeThroughTarget
