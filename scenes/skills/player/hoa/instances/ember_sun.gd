class_name EmberSun
extends Ember

## Quả cầu mặt trời: đòn 4 của Tàn Lửa. Va chạm và nổ như Ember, thêm tia lửa rơi lại phía sau,
## chớp sáng và chùm tia lửa lúc nổ.

@export_group("Mặt trời")
## Gốc của effects/fire_fist_trail.tscn: Glow (quầng sáng trên đất) và Sparks.
@export var trail: Node3D
@export var spark_texture: Texture2D

func _finish(effect_pos: Vector3) -> void:
	if _done:
		return
	super._finish(effect_pos)
	var parent := get_parent()
	ReactionFx.glow(parent, effect_pos, 3.0, Color(ReactionFx.FIRE_GLOW, 0.8),
		[[Color(ReactionFx.FIRE_GLOW, 0.0), 0.3]])
	Vfx.burst(parent, spark_texture, effect_pos, 30, 4.5, 0.7, 0.12)
	trail.reparent(parent)
	Vfx.fade_trail(trail)
