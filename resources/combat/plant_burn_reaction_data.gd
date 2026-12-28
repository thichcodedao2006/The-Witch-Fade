class_name PlantBurnReactionData
extends ReactionData

## Bùng Cháy (Quấn quanh / Gai + Hỏa): như phản ứng thường, kèm hình dây leo bắt lửa trên mục tiêu.

@export_group("VFX")
## Dây leo cháy từ chân lên (anim burn).
@export var vine_frames: SpriteFrames
@export var vine_anim: StringName = &"burn"
@export var vine_pixel_size := 0.039
@export var vine_offset := Vector2(0, 34)
## HOA-02_frames.tres: lửa đất flame_start → flame_loop → flame_end.
@export var flame_frames: SpriteFrames
## Lửa dưới chân cháy bao lâu (giây).
@export var flame_time := 2.0
@export var ember_texture: Texture2D
@export var leaf_texture: Texture2D
@export var shake_strength := 0.05
@export var sound: StringName = &"reaction_plant_burn"

func execute(packet: DamagePacket, hurt: HurtArea3D, status: StatusComponent, stacks: int) -> void:
	super.execute(packet, hurt, status, stacks)
	ReactionFx.plant_burn(hurt.owner as Node3D, self)
