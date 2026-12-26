class_name ReactionData
extends Resource

# Quy định khi gặp một hiệu ứng (VD hỏa lên hiệu ứng trói)
# Lớp này: phản ứng gây một đòn sát thương lên mục tiêu (Bùng Cháy).
# Phản ứng làm việc khác (tạo vùng khí độc…) thì tạo lớp con và ghi đè execute().

@export var id: StringName = &""
@export var display_name := ""
@export var enabled := true
## Hiệu ứng trên mục tiêu có thể kích nổ (chất mồi)
@export var primer_tags: Array[StringName] = []
## Hệ của đòn kích nổ
@export var trigger_element: Constants.Element = Constants.Element.HOA
@export var consume_primer := true
@export var base_power := 50.0
## Power cộng thêm theo số tầng của một thẻ, vd. +25 mỗi tầng Gai
@export var bonus_stack_tag: StringName = &""
@export var bonus_power_per_stack := 0.0
@export var cooldown_per_target := 3.0
## Bật nếu đòn đánh thường (can_trigger_reaction = false) vẫn được phép kích phản ứng này.
@export var allow_basic_trigger := false
## Nếu khác rỗng, đòn kích phải có áp trạng thái mang tag này (vd. &"burn" cho Quấn quanh + Cháy).
@export var required_apply_status_tag: StringName = &""

## Tác dụng của phản ứng. ReactionResolver gọi SAU khi đã gỡ chất mồi (nếu consume_primer),
## bật hồi phản ứng và phát EventBus.reaction_triggered.
## stacks: số tầng của bonus_stack_tag đếm TRƯỚC khi gỡ chất mồi.
func execute(packet: DamagePacket, hurt: HurtArea3D, _status: StatusComponent, stacks: int) -> void:
	if base_power + bonus_power_per_stack * stacks <= 0.0:
		return
	var rp := DamagePacket.new()
	rp.source = packet.source
	rp.skill_id = id
	rp.power = base_power + bonus_power_per_stack * stacks
	rp.element = trigger_element
	rp.is_reaction = true
	rp.can_trigger_reaction = false
	rp.apply_element_relation = false      # không nhân hệ số khắc: đây là sát thương "lên hiệu ứng"
	rp.hit_position = packet.hit_position
	hurt.receive_hit(rp)
