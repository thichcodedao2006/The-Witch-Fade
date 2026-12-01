## Ngọc nguyên tố cạnh thanh kỹ năng = đòn nền (chuột trái).
## Lõi đổi theo hệ của đòn nền (Hỏa / Mộc); vòng ngoài nạp đầy khi đòn nền hết hồi chiêu.
extends Control
class_name TWFElementOrb

@export var core_hoa: Texture2D
@export var core_moc: Texture2D
@export var fill_hoa: Texture2D
@export var fill_moc: Texture2D

@onready var core: TextureRect = $Core
@onready var ring: TextureProgressBar = $Ring

var caster: SkillCaster
var data: SkillData

func bind(p_caster: SkillCaster, p_data: SkillData) -> void:
	caster = p_caster
	data = p_data
	var is_moc := p_data != null and p_data.element == Constants.Element.MOC
	core.texture = core_moc if is_moc else core_hoa
	ring.texture_progress = fill_moc if is_moc else fill_hoa
	tooltip_text = p_data.display_name if p_data else ""
	ring.value = 100.0

func _process(_delta: float) -> void:
	if caster == null or data == null:
		return
	ring.value = (1.0 - caster.get_cooldown_ratio(data)) * 100.0
