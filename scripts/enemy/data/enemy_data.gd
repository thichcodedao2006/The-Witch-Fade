# res://enemies/enemy_data.gd
class_name EnemyData
extends Resource

enum Aggression { AGGRESSIVE, NEUTRAL }

@export var id: StringName = &""
@export var display_name := ""
@export var element: Constants.Element = Constants.Element.NONE

@export_group("Chỉ số")
@export var max_health := 100.0
@export var defense := 0.0
@export var move_speed := 3.0
@export var spell_damage := 100.0

@export_group("Hành vi")
## AGGRESSIVE: thấy là đánh. NEUTRAL: chỉ đánh khi bị đánh trước.
@export var aggression: Aggression = Aggression.AGGRESSIVE
@export var lose_range := 12.0        # người chơi xa hơn thì bỏ đuổi
@export var leash_range := 15.0       # cách vị trí gốc xa hơn thì quay về
## Bật: leash_range là giới hạn cứng, bị đánh từ xa cũng không nới, và nhà không bao giờ bị dời.
@export var strict_leash := false
@export var patrol_wait := 1.5        # đứng chờ ở mỗi điểm tuần tra
@export var wander_radius := 0.0
@export var attacks: Array[EnemyAttack] = []
@export var phases: Array[EnemyPhase] = []
## Đuổi tới tầm đòn gần nhất (max_range nhỏ nhất) thì đứng lại chờ hồi chiêu,
## không lấn vào đẩy người chơi. Tắt: áp sát tới 1 m như cũ.
@export var hold_at_attack_range := false
## Đánh xong đứng nghỉ chừng này giây (lệch ±20%) rồi mới đuổi tiếp. 0 = đuổi ngay.
@export var rest_after_attack := 0.0

@export_group("Nhận đòn")
## Không bị đẩy lùi, không bị khựng.
@export var stagger_immune := false
## id hiệu ứng -> tỉ lệ kháng. Vd. { &"root": 0.5 }
@export var status_resistances: Dictionary = {}

@export_group("Khi bị hạ")
@export var xp := 10
## Vật phẩm rơi, mỗi dòng tung riêng (GameManager trao thẳng vào túi người chơi).
@export var drops: Array[ItemDrop] = []
## Cờ WorldState bật khi bị hạ, vd. "moc.miniboss.defeated".
@export var defeat_flag := ""

@export_group("Đặc tính")
@export var is_boss := false
## Nhạc khi đánh boss (EventBus.boss_fight_started). Để trống: giữ nhạc khu.
@export var boss_music: AudioStream
## Mini-boss: khống chế ngắn hơn quái thường (theo miniboss_duration_mult của từng hiệu ứng).
@export var is_miniboss := false
@export var is_flying := false
