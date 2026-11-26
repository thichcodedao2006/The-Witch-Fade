# res://scripts/area/see_through_zone.gd
class_name SeeThroughZone
extends Area3D

## Vùng đặt phía sau một vật cản (hoặc một cụm vật cản).
## Người chơi bước vào vùng → mọi vật cản dùng shader see_through_env có gốc nằm trong
## fade_radius quanh fade_center sẽ mờ đi; bước ra → hiện lại.
## Thiết lập: Collision Layer trống, Collision Mask = layer thân người chơi.

## Tâm vùng làm mờ (Marker3D đặt ở chân vật cản). Trống: dùng vị trí của chính zone.
@export var fade_center: Node3D
## Bán kính (mét, trên mặt phẳng XZ) quanh tâm: vật cản có gốc nằm trong đó sẽ mờ.
@export var fade_radius := 1.0

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func get_fade_center() -> Vector3:
	return (fade_center if fade_center else self).global_position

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
