class_name ItemDrop
extends Resource

## Một món quái có thể rơi khi bị hạ. Gán vào EnemyData.drops.

@export var item_id: StringName = &""
@export_range(0.0, 1.0, 0.01) var chance := 1.0
@export var amount := 1
