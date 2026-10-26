# training_dummy.gd
extends CharacterBody3D

@export var auto_reset_time := 3.0      # tự hồi đầy máu sau 3 giây không bị đánh

@onready var stats: StatsComponent = $StatsComponent
@onready var health: HealthComponent = $HealthComponent
@onready var status: StatusComponent = $StatusComponent
@onready var hurt_area: HurtArea3D = $HurtArea3D
@onready var label: Label3D = $Label3D

var _idle_time := 0.0

func _ready() -> void:
	add_to_group("enemy")

	health.max_health = stats.get_value(Constants.Stat.MAX_HEALTH)
	health.reset()

	health.health_changed.connect(_on_health_changed)
	health.died.connect(health.reset)    # hình nộm không bao giờ chết hẳn

func _process(_delta: float) -> void:
	_update_label()

func _physics_process(delta: float) -> void:
	_idle_time += delta
	if _idle_time >= auto_reset_time and health.current < health.max_health:
		health.reset()

func _on_health_changed(_current: float, _max: float) -> void:
	_idle_time = 0.0

func _update_label() -> void:
	var lines: PackedStringArray = [
		"%.0f / %.0f" % [health.current, health.max_health],
	]
	for s in status.get_active():
		lines.append("%s %.1fs" % [s.data.display_name, s.time_left])
	label.text = "\n".join(lines)
