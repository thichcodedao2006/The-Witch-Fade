class_name QuestData
extends Resource

## Mô tả một nhiệm vụ. Trạng thái không nằm ở đây — QuestData là dữ liệu
## chỉ đọc, dùng chung cho mọi lần chơi, giống SkillData và ItemData.

enum Type { MAIN, SIDE }

@export var id: StringName = &""
@export var title := ""
@export_multiline var summary := ""
@export var type: Type = Type.MAIN

@export var objectives: Array[QuestObjective] = []
## Bật (mặc định): tracker HUD hiện TỪNG BƯỚC — chỉ tới mục tiêu chưa xong đầu tiên.
##   Dùng cho quest điều tra / có tính bước (tránh lộ bước sau).
## Tắt: tracker HUD hiện ĐỦ mọi mục tiêu ngay từ đầu — quest đơn giản kiểu đánh quái,
##   hoặc "gom 3 thứ này, thứ tự tùy ý".
## Chỉ ảnh hưởng hiển thị; tiến độ mọi mục tiêu luôn được tính.
## Nhật ký (sổ) luôn hiện đủ mục tiêu, trừ always_hidden / hidden_until_reached chưa tới.
@export var sequential := true

@export_group("Điều kiện nhận")
## Dùng chung quy ước với NPCDialog: cờ WorldState.
@export var require_flags: Array[String] = []
@export var forbid_flags: Array[String] = []
## Tự nhận ngay khi đủ điều kiện, không cần NPC giao (SQ-MOC-01, MQ-MOC-05).
@export var auto_start := false
## Tự hoàn thành khi xong mục tiêu cuối, không cần quay về báo cáo
## (MQ-MOC-04A: "không cần NPC trả nhiệm vụ").
@export var auto_complete := false
## Ẩn khỏi HUD. Vẫn chạy ngầm: tiến độ vẫn tính, thưởng vẫn trao.
@export var hidden := false
## Tự lộ ra khi có tiến độ đầu tiên — kiểu "làm rồi mới biết".
@export var reveal_on_progress := false
## Nhiệm vụ khám phá (vd. câu cá): không hiện dấu trên minimap / bản đồ lớn — để người chơi tự tìm ra.
## Dấu "!" / "?" trên đầu NPC vẫn hiện (chỉ thấy khi đã đến gần).
@export var exploration := false

@export_group("Phần thưởng")
@export var reward_gold := 0
@export var reward_xp := 0
@export var reward_items: Dictionary[StringName, int] = {}
## Cờ bật khi hoàn thành, ngoài cờ "quest.<id>.done" mà QuestManager tự bật.
@export var reward_flags: Array[String] = []
## Counter cộng +1 khi hoàn thành (vd. "moc.trust.trials_done" cho chuỗi nhiệm vụ chứng minh năng lực).
@export var reward_counters: Array[String] = []

func is_available() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	for f in forbid_flags:
		if WorldState.is_set(f):
			return false
	return true
