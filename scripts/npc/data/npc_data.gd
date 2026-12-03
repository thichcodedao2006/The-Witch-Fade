# res://npc/core/npc_data.gd
class_name NPCData
extends Resource

## Dữ liệu một loại NPC: tên, tốc độ, cách đứng chờ, cách đi theo, cách bỏ chạy, hội thoại.
## Điểm tuần (patrol_points) đặt trên instance trong map, không nằm ở đây.

enum IdleBehavior { STAND, WANDER }

@export var npc_id: StringName = &""
@export var display_name := ""

@export_group("Di chuyển")
@export var walk_speed := 1.5
@export var run_speed := 3.5

@export_group("Đứng chờ")
@export var idle_behavior: IdleBehavior = IdleBehavior.STAND
## Bán kính đi lòng vòng quanh chỗ đặt (khi WANDER và không có patrol_points).
@export var wander_radius := 3.0
@export var wait_min := 1.5
@export var wait_max := 4.0

@export_group("Đi theo")
## Bắt đầu đi khi cách mục tiêu xa hơn khoảng này.
@export var follow_distance := 2.5
## Dừng lại khi đã gần mục tiêu hơn khoảng này.
@export var follow_stop_distance := 1.5
## Xa hơn khoảng này thì chạy (run_speed) thay vì đi bộ.
@export var follow_run_distance := 5.0
## Xa hơn khoảng này thì dịch chuyển tới cạnh mục tiêu. 0 = không bao giờ.
@export var follow_teleport_distance := 15.0

@export_group("Bỏ chạy")
@export var can_flee := false
## Bỏ chạy tới khi cách quái gần nhất xa hơn khoảng này.
@export var flee_safe_distance := 7.0
## Hết quái trong tầm bao lâu thì bình tĩnh lại (giây).
@export var calm_time := 2.0
## Không chạy xa chỗ đặt (nhà) quá khoảng này (mét). Vượt quá thì vòng về phía nhà. 0 = không giới hạn.
@export var flee_leash := 8.0
## Bị vây nhiều phía hoặc bị dồn vào góc → co rúm tại chỗ thay vì chạy giật qua lại.
@export var cower_when_surrounded := true
## 0..1. Độ dài hướng thoát trung bình nhỏ hơn mức này = đang bị vây. Lớn hơn = dễ bị coi là vây.
@export var surround_threshold := 0.45
## Cần ít nhất bấy nhiêu quái trong tầm mới xét bao vây.
@export var surround_min_threats := 2
## Co rúm ít nhất bao lâu rồi mới xét chạy lại (giây).
@export var cower_time := 2.0

@export_group("Hội thoại")
## Chọn hội thoại ưu tiên cao nhất đang thỏa điều kiện cờ WorldState.
@export var dialogs: Array[NPCDialog] = []
