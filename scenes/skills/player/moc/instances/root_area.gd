# res://skills/moc/MOC-02_root_bind/root_ring.gd
extends SkillEntity

## Vòng trải phẳng của Rễ Trói: chạy animation xuất hiện, đứng yên trong lúc rễ còn,
## rồi mờ dần và biến mất cùng lúc rễ hạ xuống.

@export var ring: AnimatedSprite3D
## Tên animation xuất hiện của vòng.
@export var anim_appear: StringName = &"telegraph"
## Thời gian mờ dần (giây). Nên gần bằng độ dài animation rễ hạ xuống.
@export var fade_time := 0.4

func _ready() -> void:
	var d := data as AreaSkillData
	ring.play(anim_appear)

	# Vòng tồn tại suốt thời gian báo trước + thời gian rễ đứng
	var delay: float = d.get_delay(level) if d else 0.0
	var hold: float = d.get_control_duration(level) if d else 1.5
	await wait(delay + hold)
	if not still_valid():
		return

	# Mờ dần rồi biến mất
	var tween := create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, fade_time)
	await tween.finished
	queue_free()
