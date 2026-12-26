class_name ToxicGasReactionData
extends ReactionData

## Khí độc (Độc + Cháy): đòn Hỏa trúng mục tiêu đang trúng Độc → tạo một vùng khí độc quanh mục tiêu.
## Ai đứng trong vùng cứ mỗi tick_interval giây lại bị cộng thêm stacks_per_tick tầng Độc.
## base_power > 0 thì kèm thêm một đòn sát thương như phản ứng thường (mặc định không có).

@export_group("Vùng khí độc")
@export var radius := 3.0
## Thời gian vùng khí tồn tại (giây).
@export var lifetime := 2.0
@export var tick_interval := 0.2
## Hiệu ứng Độc cộng vào mục tiêu trong vùng.
@export var poison_status: StatusData
@export var stacks_per_tick := 1

@export_group("VFX")
## Vùng khí nằm trên đất: anim start → loop (vẽ cho bán kính 3 m).
@export var zone_frames: SpriteFrames
@export var sound: StringName = &"reaction_toxic_gas"
## Tàn lửa bắn ra lúc độc bắt lửa.
@export var ember_texture: Texture2D
## Ảnh một cụm khói (lấy vùng puff_region nếu ảnh là sprite sheet).
@export var puff_texture: Texture2D
## Vùng cắt trong puff_texture. Kích thước 0 = dùng cả ảnh.
@export var puff_region := Rect2()
## Số khung xếp ngang trong ảnh khói (hạt chạy hết các khung trong đời của nó).
@export var puff_frames := 1
@export var color := Color(0.55, 0.9, 0.35, 0.65)
@export var puff_size := 1.4
@export var puff_amount := 28

func execute(packet: DamagePacket, hurt: HurtArea3D, status: StatusComponent, stacks: int) -> void:
	super.execute(packet, hurt, status, stacks)
	var target := hurt.owner as Node3D
	if target == null or target.get_parent() == null:
		return
	var cloud := ToxicGasCloud.new()
	cloud.config = self
	cloud.source = packet.source if is_instance_valid(packet.source) else null
	cloud.mask = hurt.collision_layer       # chỉ nhắm cùng phe với mục tiêu vừa trúng đòn
	target.get_parent().add_child(cloud)
	cloud.global_position = target.global_position
