class_name ReactionData
extends Resource

# Quy định khi gặp một hiệu ứng (VD hỏa lên hiệu ứng trói)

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
