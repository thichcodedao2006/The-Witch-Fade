class_name StatusData
extends Resource

@export var id: StringName = &""
@export var display_name := ""
@export var duration := 1.5
@export var max_stacks := 1
@export var stack_rule: Constants.StackRule = Constants.StackRule.REFRESH
## Thẻ để phản ứng đọc, vd. &"root", &"thorn", &"leech"
@export var tags: Array[StringName] = []
## true: thời gian bị nhân hệ số khống chế của ElementChart (+25% khi khắc…)
@export var is_control := false
