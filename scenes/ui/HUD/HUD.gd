# res://assets/ui/hud/hud.gd
extends CanvasLayer

## HUD trong lúc chơi. Tìm Player rồi giao component tương ứng cho từng thành phần.

#@onready var health_bar: HealthBar = %HealthBar
#@onready var mana_bar: ManaBar = %ManaBar
@onready var skill_bar: SkillBar = %SkillBar
@onready var interact_prompt: InteractPrompt = %InteractPrompt

func _ready() -> void:
	EventBus.interact_prompt_shown.connect(interact_prompt.show_at)
	EventBus.interact_prompt_hidden.connect(interact_prompt.hide_prompt)
	await get_tree().process_frame            # chờ Player sẵn sàng
	var player: PlayerCharacter= get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if player:
		bind_player(player)

## Gọi lại khi Player được tạo mới (chuyển khu, hồi sinh).
func bind_player(player: PlayerCharacter) -> void:
	#health_bar.bind(player.health)
	#mana_bar.bind(player.mana)
	skill_bar.bind(player.skill_caster)
