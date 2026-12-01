class_name QueenVenomOrb
extends ThrowArc

## Quả độc bay vòng cung của QBEE-02 (Phóng độc).
## ThrowArc lo toàn bộ đường bay parabol và phát signal landed(pos).

func _ready() -> void:
	var anim_body := body as AnimatedSprite3D
	if anim_body and anim_body.sprite_frames and anim_body.sprite_frames.has_animation(&"projectile"):
		anim_body.play(&"projectile")
